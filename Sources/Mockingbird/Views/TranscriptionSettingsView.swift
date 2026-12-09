import SwiftUI

struct TranscriptionSettingsView: View {
    @EnvironmentObject private var recorder: RecordingManager

    private var languageName: String {
        switch recorder.transcriptionLocaleIdentifier {
        case "en-US": "English (United States)"
        case "fr-CA": "French (Canada)"
        default: "English (Canada)"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Label("Speech recognition", systemImage: "waveform")
                    .font(.title2.weight(.semibold))
                Text("Choose the language used when Mockingbird creates a transcript from a saved class recording.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("TRANSCRIPTION LANGUAGE")
                    .font(.caption.weight(.semibold))
                    .tracking(0.7)
                    .foregroundStyle(.secondary)
                Picker("Language", selection: $recorder.transcriptionLocaleIdentifier) {
                    Text("English (Canada)").tag("en-CA")
                    Text("English (United States)").tag("en-US")
                    Text("French (Canada)").tag("fr-CA")
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 12) {
                Image(systemName: recorder.speechAssetsReady ? "checkmark.seal.fill" : "arrow.down.circle")
                    .font(.title2)
                    .foregroundStyle(recorder.speechAssetsReady ? .green : .secondary)
                    .frame(width: 40, height: 40)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    Text(recorder.speechAssetsReady ? "Language assets ready" : "On-device language assets")
                        .font(.subheadline.weight(.semibold))
                    Text(recorder.isPreparingSpeechAssets
                         ? "Preparing \(languageName)…"
                         : recorder.speechAssetsReady
                            ? "Speech recognition is ready to run locally."
                            : "Download the required Apple speech assets before going offline.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if recorder.isPreparingSpeechAssets {
                    ProgressView().controlSize(.small)
                } else {
                    Button(recorder.speechAssetsReady ? "Ready" : "Prepare") {
                        recorder.prepareSpeechAssets()
                    }
                    .disabled(recorder.speechAssetsReady || recorder.isTranscribing || recorder.isRecording)
                }
            }
            .padding(12)
            .background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))

            if let message = recorder.transcriptionMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Label("Audio and transcripts remain on this Mac. Apple’s speech recognition processes recordings on-device when supported.", systemImage: "lock.shield")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(width: 440)
        .disabled(recorder.isPreparingSpeechAssets || recorder.isTranscribing)
    }
}
