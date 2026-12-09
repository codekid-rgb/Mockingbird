import SwiftUI

struct TranscriptionSettingsView: View {
    @EnvironmentObject private var recorder: RecordingManager
    @AppStorage("localLLMEndpoint") private var localLLMEndpoint = "http://127.0.0.1:8081"
    @AppStorage("localLLMModel") private var localLLMModel = "local-model"
    @State private var modelTestMessage: String?
    @State private var isTestingModel = false

    private var languageName: String {
        switch recorder.transcriptionLocaleIdentifier {
        case "en-US": "English (United States)"
        case "fr-CA": "French (Canada)"
        default: "English (Canada)"
        }
    }

    private func testLocalModel() {
        isTestingModel = true
        modelTestMessage = "Connecting to Ollama…"
        Task {
            do {
                _ = try await LocalLanguageModelService().generate(
                    system: "Reply with the single word READY.",
                    prompt: "Reply with READY."
                )
                modelTestMessage = "Connected. The local model responded."
            } catch {
                modelTestMessage = error.localizedDescription
            }
            isTestingModel = false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Label("Speech & study AI", systemImage: "waveform")
                    .font(.title2.weight(.semibold))
                Text("Configure on-device transcription, automatic speaker separation, and your private language model for class summaries and study questions.")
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

            Toggle("Automatically identify speakers after transcription", isOn: $recorder.speakerDiarizationEnabled)
                .toggleStyle(.switch)
            Text("Uses a local Core ML diarization model to detect who spoke when. The first run downloads and compiles the model; speaker names can be corrected in the transcript.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let diarizationMessage = recorder.diarizationMessage {
                Text(diarizationMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            if let message = recorder.transcriptionMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Label("Local language model", systemImage: "cpu")
                    .font(.headline)
                Text("Mockingbird connects to an OpenAI-compatible local inference server, such as llama.cpp or Ollama. It can run on this Mac or another computer on your private LAN.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                TextField("Server base URL (for example http://192.168.1.20:8081)", text: $localLLMEndpoint)
                    .textFieldStyle(.roundedBorder)
                TextField("Model name (server-dependent)", text: $localLLMModel)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    if let modelTestMessage {
                        Text(modelTestMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button(isTestingModel ? "Testing…" : "Test local model") {
                        testLocalModel()
                    }
                    .disabled(isTestingModel || localLLMModel.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Label("Audio and transcripts remain on this Mac. Summary and Q&A text is sent only to the model server address you configure.", systemImage: "lock.shield")

                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(width: 440)
        .disabled(recorder.isPreparingSpeechAssets || recorder.isTranscribing)
    }
}
