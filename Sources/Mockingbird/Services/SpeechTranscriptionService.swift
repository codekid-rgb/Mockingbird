import AVFoundation
import Foundation
import Speech

struct SpeechTranscriptionService {
    enum TranscriptionError: LocalizedError {
        case unsupportedOperatingSystem
        case unavailable
        case unsupportedLocale(String)
        case noResults

        var errorDescription: String? {
            switch self {
            case .unsupportedOperatingSystem:
                return "SpeechAnalyzer file transcription requires macOS 27 or later."
            case .unavailable:
                return "Apple's on-device speech transcriber is unavailable on this Mac."
            case .unsupportedLocale(let locale):
                return "Apple Speech does not currently support the language \(locale)."
            case .noResults:
                return "SpeechAnalyzer completed but returned no transcript segments."
            }
        }
    }

    func prepare(localeIdentifier: String = "en-CA") async throws {
        guard #available(macOS 27.0, *) else {
            throw TranscriptionError.unsupportedOperatingSystem
        }
        guard SpeechTranscriber.isAvailable else {
            throw TranscriptionError.unavailable
        }
        guard let locale = await SpeechTranscriber.supportedLocale(
            equivalentTo: Locale(identifier: localeIdentifier)
        ) else {
            throw TranscriptionError.unsupportedLocale(localeIdentifier)
        }

        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
    }

    func transcribe(
        audioURL: URL,
        sessionID: UUID,
        localeIdentifier: String = "en-CA"
    ) async throws -> TranscriptDocument {
        guard #available(macOS 27.0, *) else {
            throw TranscriptionError.unsupportedOperatingSystem
        }
        guard SpeechTranscriber.isAvailable else {
            throw TranscriptionError.unavailable
        }
        guard FileManager.default.fileExists(atPath: audioURL.path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        guard let locale = await SpeechTranscriber.supportedLocale(
            equivalentTo: Locale(identifier: localeIdentifier)
        ) else {
            throw TranscriptionError.unsupportedLocale(localeIdentifier)
        }

        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }

        let asset = AVURLAsset(url: audioURL)
        let provider = try await AssetInputSequenceProvider.provider(
            from: asset,
            compatibleWith: [transcriber],
            priority: .userInitiated
        )
        let analyzer = SpeechAnalyzer(modules: [transcriber])

        let resultTask = Task { () throws -> [TranscriptSegment] in
            var segments: [TranscriptSegment] = []
            for try await result in transcriber.results {
                let text = String(result.text.characters)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                segments.append(
                    TranscriptSegment(
                        startSeconds: CMTimeGetSeconds(result.range.start),
                        endSeconds: CMTimeGetSeconds(result.range.end),
                        text: text,
                        isFinal: result.isFinal
                    )
                )
            }
            return segments
        }

        do {
            let lastSampleTime = try await analyzer.analyzeSequence(provider.analyzerInputs)
            if let lastSampleTime {
                try await analyzer.finalizeAndFinish(through: lastSampleTime)
            } else {
                await analyzer.cancelAndFinishNow()
            }
            let segments = try await resultTask.value
            guard !segments.isEmpty else { throw TranscriptionError.noResults }

            return TranscriptDocument(
                sessionID: sessionID,
                generatedAt: .now,
                localeIdentifier: locale.identifier,
                engine: "Apple SpeechAnalyzer / SpeechTranscriber",
                segments: segments
            )
        } catch {
            resultTask.cancel()
            await analyzer.cancelAndFinishNow()
            throw error
        }
    }
}
