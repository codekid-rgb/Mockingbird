import Combine
import Foundation

@MainActor
final class SessionLibrary: ObservableObject {
    @Published private(set) var sessions: [LectureSession] = []
    @Published var storageError: String?

    private let store: SessionStore?
    private var transcriptCache: [UUID: TranscriptDocument] = [:]
    private var notesCache: [UUID: String] = [:]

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
        transcriptCache.removeAll(keepingCapacity: true)
        notesCache.removeAll(keepingCapacity: true)
    }

    func update(_ session: LectureSession) throws {
        guard let store else {
            throw LibraryError.storageUnavailable
        }
        try store.write(session)
        refresh()
    }

    func delete(_ session: LectureSession) throws {
        guard let store else { throw LibraryError.storageUnavailable }
        try store.delete(session)
        transcriptCache[session.id] = nil
        notesCache[session.id] = nil
        refresh()
    }

    func notes(for session: LectureSession) -> String {
        if let cached = notesCache[session.id] { return cached }
        let loaded = store?.loadNotes(for: session) ?? ""
        notesCache[session.id] = loaded
        return loaded
    }

    func saveNotes(_ notes: String, for session: LectureSession) throws {
        guard let store else { throw LibraryError.storageUnavailable }
        try store.writeNotes(notes, for: session)
        notesCache[session.id] = notes
    }

    func transcript(for session: LectureSession) -> TranscriptDocument? {
        if let cached = transcriptCache[session.id] { return cached }
        guard let loaded = store?.loadTranscript(for: session) else { return nil }
        transcriptCache[session.id] = loaded
        return loaded
    }

    func saveTranscript(_ transcript: TranscriptDocument, for session: LectureSession) throws {
        guard let store else { throw LibraryError.storageUnavailable }
        try store.writeTranscript(transcript, for: session)
        transcriptCache[session.id] = transcript
    }

    func liveTranscript(for session: LectureSession) -> String? {
        store?.loadLiveTranscript(for: session)
    }

    func summary(for session: LectureSession) -> String? {
        store?.loadSummary(for: session)
    }

    func saveSummary(_ summary: String, for session: LectureSession) throws {
        guard let store else { throw LibraryError.storageUnavailable }
        try store.writeSummary(summary, for: session)
    }

    func directoryURL(for session: LectureSession) -> URL? {
        guard let store else { return nil }
        let url = store.directory(for: session)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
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
        if transcript(for: session)?.plainText.localizedCaseInsensitiveContains(query) == true {
            return true
        }
        return notes(for: session).localizedCaseInsensitiveContains(query)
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
