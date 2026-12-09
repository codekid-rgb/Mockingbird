import Foundation

struct LectureSession: Codable, Identifiable, Hashable {
    enum State: String, Codable {
        case recording
        case completed
        case interrupted
    }

    let id: UUID
    var title: String
    var subject: String
    let startedAt: Date
    var endedAt: Date?
    var state: State
    var audioFile: String

    init(id: UUID = UUID(), title: String = "Untitled lecture", subject: String = "Unsorted",
         startedAt: Date = .now, endedAt: Date? = nil, state: State = .recording,
         audioFile: String = "audio.caf") {
        self.id = id
        self.title = title
        self.subject = subject
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.state = state
        self.audioFile = audioFile
    }

    var folderName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmmss"
        return formatter.string(from: startedAt) + "_" + String(id.uuidString.prefix(8))
    }
}
