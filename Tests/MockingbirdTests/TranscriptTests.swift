import XCTest
@testable import Mockingbird

final class TranscriptTests: XCTestCase {
    private func makeDocument() -> TranscriptDocument {
        TranscriptDocument(
            sessionID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            generatedAt: Date(timeIntervalSince1970: 0),
            localeIdentifier: "en-CA",
            engine: "Test engine",
            segments: [
                TranscriptSegment(startSeconds: 65, endSeconds: 72, text: "Hydraulic pressure", isFinal: true),
                TranscriptSegment(startSeconds: 3661, endSeconds: 3668, text: "Pump displacement", isFinal: true)
            ]
        )
    }

    func testTranscriptMarkdownIncludesTimestampsAndText() {
        let document = makeDocument()
        XCTAssertTrue(document.markdown.contains("[01:05]"))
        XCTAssertTrue(document.markdown.contains("[01:01:01]"))
        XCTAssertTrue(document.markdown.contains("Hydraulic pressure"))
        XCTAssertTrue(document.plainText.contains("Pump displacement"))
    }

    func testTranscriptJSONIsExportableAndContainsSegments() throws {
        let document = makeDocument()
        let json = try XCTUnwrap(document.json)
        XCTAssertTrue(json.contains("en-CA"))
        XCTAssertTrue(json.contains("Hydraulic pressure"))

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(TranscriptDocument.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.segments.count, 2)
        XCTAssertEqual(decoded.plainText, document.plainText)
    }
}
