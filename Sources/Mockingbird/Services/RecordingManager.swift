import AVFoundation
import Combine
import Foundation

@MainActor
final class RecordingManager: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var currentSession: LectureSession?
    @Published var errorMessage: String?
    @Published private(set) var isTranscribing = false
    @Published private(set) var isPreparingSpeechAssets = false
    @Published private(set) var speechAssetsReady = false
    @Published var transcriptionMessage: String?
    @Published var transcriptionLocaleIdentifier: String {
        didSet {
            UserDefaults.standard.set(transcriptionLocaleIdentifier, forKey: "transcriptionLocaleIdentifier")
            speechAssetsReady = false
        }
    }

    private let transcriptionService = SpeechTranscriptionService()
    private let engine = AVAudioEngine()
    private var audioFile: AVAudioFile?
    private var store: SessionStore?
    private var sleepAssertion: NSObjectProtocol?
    private var audioWriteMonitor: AudioWriteMonitor?

    init() {
        transcriptionLocaleIdentifier = UserDefaults.standard.string(forKey: "transcriptionLocaleIdentifier") ?? "en-CA"
        do {
            store = try SessionStore()
        } catch {
            errorMessage = "Could not create local session storage: \(error.localizedDescription)"
        }
    }

    func startRecording(title: String = "Untitled class", subject: String = "Unsorted") {
        guard !isRecording else { return }
        guard let store else {
            errorMessage = "Local session storage is unavailable."
            return
        }

        let permission = AVCaptureDevice.authorizationStatus(for: .audio)
        switch permission {
        case .authorized:
            beginCapture(store: store, title: title, subject: subject)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    if granted {
                        self.beginCapture(store: store, title: title, subject: subject)
                    } else {
                        self.errorMessage = "Microphone access was not granted. Enable it in System Settings."
                    }
                }
            }
        case .denied, .restricted:
            errorMessage = "Microphone access is disabled. Enable it in System Settings > Privacy & Security > Microphone."
        @unknown default:
            errorMessage = "The microphone permission state is unknown."
        }
    }

    private func beginCapture(store: SessionStore, title: String, subject: String) {
        guard !isRecording else { return }
        var pendingSession: LectureSession?

        do {
            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanSubject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
            let session = LectureSession(
                title: cleanTitle.isEmpty ? "Untitled class" : cleanTitle,
                subject: cleanSubject.isEmpty ? "Unsorted" : cleanSubject
            )
            pendingSession = session
            let directory = store.directory(for: session)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try store.write(session)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw RecordingError.noInputFormat
            }

            let fileURL = store.audioURL(for: session)
            let file = try AVAudioFile(forWriting: fileURL, settings: format.settings)
            let writeMonitor = AudioWriteMonitor()
            audioFile = file
            audioWriteMonitor = writeMonitor
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
                do {
                    try file.write(from: buffer)
                } catch {
                    writeMonitor.record(error)
                }
            }

            engine.prepare()
            try engine.start()
            currentSession = session
            sleepAssertion = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled],
                reason: "Mockingbird is recording a class"
            )
            isRecording = true
            errorMessage = nil
            transcriptionMessage = nil
        } catch {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            audioFile = nil
            if let pendingSession {
                try? store.delete(pendingSession)
            }
            errorMessage = "Could not start recording: \(error.localizedDescription)"
        }
    }

    func stopRecording() {
        guard isRecording, var session = currentSession else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        audioFile = nil

        let writeFailure = audioWriteMonitor?.failureDescription
        audioWriteMonitor = nil
        if let sleepAssertion {
            ProcessInfo.processInfo.endActivity(sleepAssertion)
            self.sleepAssertion = nil
        }

        session.endedAt = .now
        session.state = .completed
        do {
            try store?.write(session)
        } catch {
            errorMessage = "Audio was captured, but session metadata could not be finalized: \(error.localizedDescription)"
        }

        currentSession = nil
        isRecording = false

        if let writeFailure {
            errorMessage = "Recording stopped because audio could not be written: \(writeFailure)"
        } else {
            Task { await transcribe(session) }
        }
    }

    func prepareSpeechAssets() {
        guard !isPreparingSpeechAssets, !isTranscribing else { return }
        isPreparingSpeechAssets = true
        transcriptionMessage = "Preparing Apple's on-device speech model…"
        Task {
            do {
                try await transcriptionService.prepare(localeIdentifier: transcriptionLocaleIdentifier)
                speechAssetsReady = true
                transcriptionMessage = "Speech recognition is ready. The required model assets are installed for offline use."
            } catch {
                transcriptionMessage = "Could not prepare speech recognition: \(error.localizedDescription)"
            }
            isPreparingSpeechAssets = false
        }
    }

    func retryTranscription(for session: LectureSession) {
        guard !isRecording, !isTranscribing, !isPreparingSpeechAssets,
              let store,
              FileManager.default.fileExists(atPath: store.audioURL(for: session).path) else {
            transcriptionMessage = "The saved audio is unavailable or transcription is already running."
            return
        }
        Task { await transcribe(session) }
    }

    private func transcribe(_ session: LectureSession) async {
        guard let store else {
            transcriptionMessage = "Audio is saved, but local session storage is unavailable for transcription."
            return
        }

        isTranscribing = true
        transcriptionMessage = "Transcribing saved audio on this Mac…"
        do {
            let transcript = try await transcriptionService.transcribe(
                audioURL: store.audioURL(for: session),
                sessionID: session.id,
                localeIdentifier: transcriptionLocaleIdentifier
            )
            try store.writeTranscript(transcript, for: session)
            speechAssetsReady = true
            transcriptionMessage = "Transcript saved beside the recording as transcript.md and transcript.json."
        } catch {
            transcriptionMessage = "Transcription failed. The original audio is preserved. \(error.localizedDescription)"
        }
        isTranscribing = false
    }

    func recoverInterruptedSessions() {
        guard !isRecording, let store else { return }
        let existing = store.loadAll()
        for var session in existing where session.state == .recording {
            session.state = .interrupted
            try? store.write(session)
        }

        let recoverable = store.loadAll().filter { session in
            session.state == .interrupted &&
            FileManager.default.fileExists(atPath: store.audioURL(for: session).path) &&
            !FileManager.default.fileExists(atPath: store.transcriptURL(for: session).path)
        }
        guard !recoverable.isEmpty else { return }
        Task {
            for session in recoverable {
                await transcribe(session)
            }
        }
    }

    private final class AudioWriteMonitor {
        private let lock = NSLock()
        private var storedFailure: String?

        func record(_ error: Error) {
            lock.lock()
            defer { lock.unlock() }
            if storedFailure == nil {
                storedFailure = error.localizedDescription
            }
        }

        var failureDescription: String? {
            lock.lock()
            defer { lock.unlock() }
            return storedFailure
        }
    }

    private enum RecordingError: LocalizedError {
        case noInputFormat
        var errorDescription: String? {
            "No usable microphone input format is available."
        }
    }
}
