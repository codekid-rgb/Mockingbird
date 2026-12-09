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
            .appendingPathComponent("MockingbirdTests-\\(UUID().uuidString)", isDirectory: true)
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
}
