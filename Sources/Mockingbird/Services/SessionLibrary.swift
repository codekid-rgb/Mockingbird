import Combine
import Foundation

@MainActor
final class SessionLibrary: ObservableObject {
    @Published private(set) var sessions: [LectureSession] = []
    @Published var storageError: String?

    private let store: SessionStore?

    init() {
        do {
            store = try SessionStore()
        } catch {
            store = nil
            storageError = error.localizedDescription
        }
    }

    func refresh() {
        guard let store else { return }
        sessions = store.loadAll()
    }

    func update(_ session: LectureSession) throws {
        guard let store else {
            throw LibraryError.storageUnavailable
        }
        try store.write(session)
        refresh()
    }

    func transcript(for session: LectureSession) -> TranscriptDocument? {
        store?.loadTranscript(for: session)
    }

    func audioURL(for session: LectureSession) -> URL? {
        guard let store else { return nil }
        let url = store.audioURL(for: session)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func matches(_ session: LectureSession, query: String) -> Bool {
        if session.title.localizedCaseInsensitiveContains(query) ||
            session.subject.localizedCaseInsensitiveContains(query) {
            return true
        }
        return transcript(for: session)?.plainText.localizedCaseInsensitiveContains(query) ?? false
    }

    func markInterruptedRecordingSessions() {
        guard let store else { return }
        for var session in store.loadAll() where session.state == .recording {
            session.state = .interrupted
            try? store.write(session)
        }
        refresh()
    }

    private enum LibraryError: LocalizedError {
        case storageUnavailable
        var errorDescription: String? {
            "The local session library is unavailable."
        }
    }
}
