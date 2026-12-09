import Foundation
import FluidAudio

struct SpeakerDiarizationService {
    func labelSpeakers(in transcript: TranscriptDocument, using audioURL: URL) async throws -> TranscriptDocument {
        let diarizer = OfflineDiarizerManager()
        let result = try await diarizer.process(audioURL)
        let speakerIDs = Array(Set(result.segments.map(\\.speakerId))).sorted()
        let labels = Dictionary(
            uniqueKeysWithValues: speakerIDs.enumerated().map { index, identifier in
                (identifier, "Speaker \\(index + 1)")
            }
        )

        var updated = transcript
        for index in updated.segments.indices {
            let transcriptSegment = updated.segments[index]
            let start = transcriptSegment.startSeconds
            let end = transcriptSegment.endSeconds
            let duration = max(0.01, end - start)

            let bestMatch = result.segments.max { left, right in
                overlap(of: left, with: start, end) < overlap(of: right, with: start, end)
            }
            guard let bestMatch else { continue }
            let coverage = overlap(of: bestMatch, with: start, end) / duration
            if coverage >= 0.2 {
                updated.segments[index].speakerLabel = labels[bestMatch.speakerId]
            }
        }
        return updated
    }

    private func overlap(of segment: TimedSpeakerSegment, with start: Double, _ end: Double) -> Double {
        max(0, min(end, Double(segment.endTimeSeconds)) - max(start, Double(segment.startTimeSeconds)))
    }
}
