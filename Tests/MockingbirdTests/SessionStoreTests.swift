import XCTest
@testable import Mockingbird

final class SessionStoreTests: XCTestCase {
    func testSessionMetadataAndMarkdownNotesRoundTrip() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("MockingbirdTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = try SessionStore(rootURL: root)
        let session = LectureSession(
            title: "Hydraulics",
            subject: "Mechanics",
            startedAt: Date(timeIntervalSince1970: 1_700_000_000),
            endedAt: Date(timeIntervalSince1970: 1_700_000_600),
            state: .completed
        )

        try store.write(session)
        try store.writeNotes("# Key ideas\n\nPump displacement matters.", for: session)

        let loaded = try XCTUnwrap(store.loadAll().first)
        XCTAssertEqual(loaded.id, session.id)
        XCTAssertEqual(loaded.title, "Hydraulics")
        XCTAssertEqual(loaded.subject, "Mechanics")
        XCTAssertEqual(store.loadNotes(for: session), "# Key ideas\n\nPump displacement matters.")
    }

    func testDeletingSessionRemovesItsEntireDirectory() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("MockingbirdTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = try SessionStore(rootURL: root)
        let session = LectureSession(title: "Delete me")
        try store.write(session)
        try store.writeNotes("Private notes", for: session)

        let directory = store.directory(for: session)
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.path))

        try store.delete(session)

        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
        XCTAssertTrue(store.loadAll().isEmpty)
    }

    func testNotesDefaultToEmptyForSessionsWithoutNotes() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("MockingbirdTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = try SessionStore(rootURL: root)
        let session = LectureSession(title: "No notes")
        XCTAssertEqual(store.loadNotes(for: session), "")
    }
    func testTranscriptSpeakerLabelsRoundTrip() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("MockingbirdTests-\\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = try SessionStore(rootURL: root)
        let session = LectureSession(title: "Discussion", state: .completed)
        let transcript = TranscriptDocument(
            sessionID: session.id,
            generatedAt: .now,
            localeIdentifier: "en-CA",
            engine: "Test",
            segments: [
                TranscriptSegment(startSeconds: 12, endSeconds: 15, text: "Good morning.", isFinal: true, speakerLabel: "Instructor")
            ]
        )

        try store.writeTranscript(transcript, for: session)
        let loaded = try XCTUnwrap(store.loadTranscript(for: session))
        XCTAssertEqual(loaded.segments.first?.speakerLabel, "Instructor")
        XCTAssertTrue(loaded.markdown.contains("Instructor:"))
    }

    func testLegacyTranscriptWithoutSpeakerLabelStillDecodes() throws {
        let json = """
        {
          "sessionID": "00000000-0000-0000-0000-000000000001",
          "generatedAt": "2026-12-01T12:00:00Z",
          "localeIdentifier": "en-CA",
          "engine": "Legacy",
          "segments": [
            {
              "id": "00000000-0000-0000-0000-000000000002",
              "startSeconds": 1,
              "endSeconds": 2,
              "text": "Existing transcript",
              "isFinal": true
            }
          ]
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let transcript = try decoder.decode(TranscriptDocument.self, from: Data(json.utf8))
        XCTAssertNil(transcript.segments.first?.speakerLabel)
        XCTAssertEqual(transcript.plainText, "Existing transcript")
    }

    func testSummaryMarkdownRoundTrip() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("MockingbirdTests-\\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = try SessionStore(rootURL: root)
        let session = LectureSession(title: "Thermodynamics", state: .completed)
        let summary = "# Overview\\n\\nEnergy is conserved."
        try store.writeSummary(summary, for: session)
        XCTAssertEqual(store.loadSummary(for: session), summary)
    }

}
