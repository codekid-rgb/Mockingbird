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

    func transcript(for session: LectureSession) -> TranscriptDocument? {
        store?.loadTranscript(for: session)
    }

    func markInterruptedRecordingSessions() {
        guard let store else { return }
        for var session in store.loadAll() where session.state == .recording {
            session.state = .interrupted
            try? store.write(session)
        }
        refresh()
    }
}
