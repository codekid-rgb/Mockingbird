import XCTest
@testable import Mockingbird

final class TranscriptTests: XCTestCase {
    func testTranscriptMarkdownIncludesTimestampsAndText() {
        let document = TranscriptDocument(
            sessionID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            generatedAt: Date(timeIntervalSince1970: 0),
            localeIdentifier: "en-CA",
            engine: "Test engine",
            segments: [
                TranscriptSegment(startSeconds: 65, endSeconds: 72, text: "Hydraulic pressure", isFinal: true),
                TranscriptSegment(startSeconds: 3661, endSeconds: 3668, text: "Pump displacement", isFinal: true)
            ]
        )

        XCTAssertTrue(document.markdown.contains("[01:05]"))
        XCTAssertTrue(document.markdown.contains("[01:01:01]"))
        XCTAssertTrue(document.markdown.contains("Hydraulic pressure"))
        XCTAssertTrue(document.plainText.contains("Pump displacement"))
    }
}
