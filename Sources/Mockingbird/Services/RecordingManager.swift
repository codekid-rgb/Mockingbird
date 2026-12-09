import AVFoundation
import Combine
import Foundation

@MainActor
final class RecordingManager: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var currentSession: LectureSession?
    @Published var errorMessage: String?

    private let engine = AVAudioEngine()
    private var audioFile: AVAudioFile?
    private var store: SessionStore?
    private var sleepAssertion: NSObjectProtocol?

    init() {
        do {
            store = try SessionStore()
        } catch {
            errorMessage = "Could not create local session storage: \(error.localizedDescription)"
        }
    }

    func startRecording(title: String = "Untitled lecture", subject: String = "Unsorted") {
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

        do {
            let session = LectureSession(title: title, subject: subject)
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
            audioFile = file
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
                do {
                    try file.write(from: buffer)
                } catch {
                    // The audio file remains recoverable up to the last successfully written buffer.
                    // A later health-check can surface detailed write failures to the UI.
                }
            }

            engine.prepare()
            try engine.start()
            currentSession = session
            sleepAssertion = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled],
                reason: "Mockingbird is recording a lecture"
            )
            isRecording = true
            errorMessage = nil
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            audioFile = nil
            errorMessage = "Could not start recording: \(error.localizedDescription)"
        }
    }

    func stopRecording() {
        guard isRecording, var session = currentSession else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        audioFile = nil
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
    }

    func recoverInterruptedSessions() {
        guard !isRecording else { return }
        // A session left in the recording state means the app did not finalize it.
        // Its CAF audio file is retained for future recovery/transcription workflows.
        guard let store else { return }
        for var session in store.loadAll() where session.state == .recording {
            session.state = .interrupted
            try? store.write(session)
        }
    }

    private enum RecordingError: LocalizedError {
        case noInputFormat
        var errorDescription: String? {
            "No usable microphone input format is available."
        }
    }
}
