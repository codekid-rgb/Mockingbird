import AVFoundation
import Foundation
import Speech

final class LiveTranscriptionService {
    enum ServiceError: LocalizedError {
        case unavailable
        case onDeviceRecognitionUnavailable

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "Live speech recognition is unavailable for the selected language."
            case .onDeviceRecognitionUnavailable:
                return "This language or Mac does not support on-device live recognition. Recording will continue normally."
            }
        }
    }

    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func start(localeIdentifier: String, onUpdate: @escaping (String, Bool, String?) -> Void) throws {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)),
              recognizer.isAvailable else {
            throw ServiceError.unavailable
        }
        guard recognizer.supportsOnDeviceRecognition else {
            throw ServiceError.onDeviceRecognitionUnavailable
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        self.recognizer = recognizer
        self.request = request

        task = recognizer.recognitionTask(with: request) { result, error in
            if let result {
                let text = result.bestTranscription.formattedString
                let isFinal = result.isFinal
                DispatchQueue.main.async {
                    onUpdate(text, isFinal, nil)
                }
            }
            else if let error {
                DispatchQueue.main.async {
                    onUpdate("", true, error.localizedDescription)
                }
            }
        }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        request?.append(buffer)
    }

    func finish() {
        request?.endAudio()
        request = nil
    }

    func cancel() {
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        recognizer = nil
    }
}
