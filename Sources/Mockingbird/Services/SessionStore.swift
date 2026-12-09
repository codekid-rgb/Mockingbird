import Foundation

struct SessionStore {
    let rootURL: URL

    init(fileManager: FileManager = .default) throws {
        let base = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        rootURL = base.appendingPathComponent("Mockingbird/Sessions", isDirectory: true)
        try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
    }

    init(rootURL: URL, fileManager: FileManager = .default) throws {
        self.rootURL = rootURL
        try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
    }

    func directory(for session: LectureSession) -> URL {
        rootURL.appendingPathComponent(session.folderName, isDirectory: true)
    }

    func write(_ session: LectureSession) throws {
        let directory = directory(for: session)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(session)
        try data.write(to: directory.appendingPathComponent("metadata.json"), options: .atomic)
    }

    func writeTranscript(_ transcript: TranscriptDocument, for session: LectureSession) throws {
        let directory = directory(for: session)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let json = try encoder.encode(transcript)
        try json.write(to: directory.appendingPathComponent("transcript.json"), options: .atomic)
        try transcript.markdown.write(
            to: directory.appendingPathComponent("transcript.md"),
            atomically: true,
            encoding: .utf8
        )
    }

    func notesURL(for session: LectureSession) -> URL {
        directory(for: session).appendingPathComponent("notes.md")
    }

    func writeNotes(_ notes: String, for session: LectureSession) throws {
        let directory = directory(for: session)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try notes.write(to: notesURL(for: session), atomically: true, encoding: .utf8)
    }

    func loadNotes(for session: LectureSession) -> String {
        (try? String(contentsOf: notesURL(for: session), encoding: .utf8)) ?? ""
    }

    func loadTranscript(for session: LectureSession) -> TranscriptDocument? {
        let url = directory(for: session).appendingPathComponent("transcript.json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(TranscriptDocument.self, from: data)
    }

    func liveTranscriptURL(for session: LectureSession) -> URL {
        directory(for: session).appendingPathComponent("live-transcript.txt")
    }

    func writeLiveTranscript(_ transcript: String, for session: LectureSession) throws {
        let directory = directory(for: session)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try transcript.write(to: liveTranscriptURL(for: session), atomically: true, encoding: .utf8)
    }

    func loadLiveTranscript(for session: LectureSession) -> String? {
        try? String(contentsOf: liveTranscriptURL(for: session), encoding: .utf8)
    }

    func transcriptURL(for session: LectureSession) -> URL {
        directory(for: session).appendingPathComponent("transcript.md")
    }

    func summaryURL(for session: LectureSession) -> URL {
        directory(for: session).appendingPathComponent("summary.md")
    }

    func writeSummary(_ summary: String, for session: LectureSession) throws {
        let directory = directory(for: session)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try summary.write(to: summaryURL(for: session), atomically: true, encoding: .utf8)
    }

    func loadSummary(for session: LectureSession) -> String? {
        try? String(contentsOf: summaryURL(for: session), encoding: .utf8)
    }

    func loadAll() -> [LectureSession] {
        guard let folders = try? FileManager.default.contentsOfDirectory(
            at: rootURL, includingPropertiesForKeys: [.isDirectoryKey]
        ) else { return [] }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return folders.compactMap { folder in
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("metadata.json")),
                  let session = try? decoder.decode(LectureSession.self, from: data) else {
                return nil
            }
            return session
        }.sorted { $0.startedAt > $1.startedAt }
    }

    func delete(_ session: LectureSession) throws {
        let sessionDirectory = directory(for: session)
        guard FileManager.default.fileExists(atPath: sessionDirectory.path) else { return }
        try FileManager.default.removeItem(at: sessionDirectory)
    }

    func audioURL(for session: LectureSession) -> URL {
        directory(for: session).appendingPathComponent(session.audioFile)
    }
}
