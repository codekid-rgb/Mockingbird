import Foundation

struct TranscriptSegment: Codable, Identifiable, Hashable {
    let id: UUID
    let startSeconds: Double
    let endSeconds: Double
    let text: String
    let isFinal: Bool
    var speakerLabel: String?

    init(id: UUID = UUID(), startSeconds: Double, endSeconds: Double, text: String,
         isFinal: Bool, speakerLabel: String? = nil) {
        self.id = id
        self.startSeconds = startSeconds
        self.endSeconds = endSeconds
        self.text = text
        self.isFinal = isFinal
        self.speakerLabel = speakerLabel
    }
}

struct TranscriptDocument: Codable {
    let sessionID: UUID
    let generatedAt: Date
    let localeIdentifier: String
    let engine: String
    var segments: [TranscriptSegment]

    var plainText: String {
        segments.map { segment in
            if let speaker = segment.speakerLabel, !speaker.isEmpty {
                return "\(speaker): \(segment.text)"
            }
            return segment.text
        }.joined(separator: " ")
    }

    var json: String? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    var markdown: String {
        let formatter = ISO8601DateFormatter()
        let rows = segments.map { segment in
            let timestamp = Self.timestamp(segment.startSeconds)
            let speaker = segment.speakerLabel.map { "**\($0):** " } ?? ""
            return "- **[\(timestamp)]** \(speaker)\(segment.text)"
        }.joined(separator: "\n")

        return """
        # Class transcript

        - Class: \(sessionID.uuidString)
        - Generated: \(formatter.string(from: generatedAt))
        - Engine: \(engine)
        - Language: \(localeIdentifier)

        > This is an on-device machine transcription. Review names, technical terms, and uncertain passages against the original audio.

        \(rows)

        """
    }

    private static func timestamp(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00" }
        let total = Int(seconds)
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let remainder = total % 60
        return hours > 0
            ? String(format: "%02d:%02d:%02d", hours, minutes, remainder)
            : String(format: "%02d:%02d", minutes, remainder)
    }
}
