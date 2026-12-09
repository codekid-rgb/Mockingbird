import SwiftUI

struct TranscriptionSettingsView: View {
    @EnvironmentObject private var recorder: RecordingManager
    @AppStorage("localLLMEndpoint") private var localLLMEndpoint = "http://127.0.0.1:11434"
    @AppStorage("localLLMModel") private var localLLMModel = "qwen3.5:4b"
    @State private var modelTestMessage: String?
    @State private var isTestingModel = false
    @State private var isRefreshingModels = false
    @State private var installedModels: [String] = []
    @State private var loadedModels: [String] = []
    @State private var ollamaMessage: String?

    private var languageName: String {
        switch recorder.transcriptionLocaleIdentifier {
        case "en-US": "English (United States)"
        case "fr-CA": "French (Canada)"
        default: "English (Canada)"
        }
    }

    private func testLocalModel() {
        isTestingModel = true
        modelTestMessage = "Connecting to model…"
        Task {
            do {
                let response = try await LocalLanguageModelService().generate(
                    system: "Reply with the single word READY.",
                    prompt: "Reply with READY."
                )
                modelTestMessage = "Connected · \(response.prefix(80))"
            } catch {
                modelTestMessage = error.localizedDescription
            }
            isTestingModel = false
        }
    }

    private func refreshOllamaModels() {
        isRefreshingModels = true
        ollamaMessage = "Checking Ollama…"
        Task {
            do {
                let inventory = try await LocalLanguageModelService().ollamaInventory()
                installedModels = inventory.installedModels
                loadedModels = inventory.loadedModels
                ollamaMessage = inventory.installedModels.isEmpty
                    ? "Ollama is running, but no models are installed yet."
                    : "\(inventory.installedModels.count) installed model(s) found."
            } catch {
                installedModels = []
                loadedModels = []
                ollamaMessage = "Ollama discovery unavailable: \(error.localizedDescription)"
            }
            isRefreshingModels = false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Label("Speech & study AI", systemImage: "waveform")
                    .font(.title2.weight(.semibold))
                Text("Configure on-device transcription, automatic speaker separation, and your private language model for class summaries and study questions.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("TRANSCRIPTION LANGUAGE").font(.caption.weight(.semibold))
                    .tracking(0.7).foregroundStyle(.secondary)
                Picker("Language", selection: $recorder.transcriptionLocaleIdentifier) {
                    Text("English (Canada)").tag("en-CA")
                    Text("English (United States)").tag("en-US")
                    Text("French (Canada)").tag("fr-CA")
                }
                .labelsHidden().pickerStyle(.menu)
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
                    Text(recorder.isPreparingSpeechAssets ? "Preparing \(languageName)…" :
                         recorder.speechAssetsReady ? "Speech recognition is ready to run locally." :
                         "Download the required Apple speech assets before going offline.")
                        .font(.caption).foregroundStyle(.secondary)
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
            .padding(12).background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))

            Toggle("Automatically identify speakers after transcription", isOn: $recorder.speakerDiarizationEnabled)
                .toggleStyle(.switch)
            Text("Runs the locally installed Core ML diarization model after transcription to estimate who spoke when. Speaker names can be corrected in the transcript.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let message = recorder.diarizationMessage {
                Text(message).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
            if let message = recorder.transcriptionMessage {
                Text(message).font(.footnote).foregroundStyle(.secondary)
                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }

            AppUpdateSettingsView()

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Label("Local language model", systemImage: "cpu").font(.headline)
                Text("Connect to Ollama or another OpenAI-compatible local inference server. Ollama discovery lists installed models and identifies which are currently loaded in memory.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                TextField("Server base URL", text: $localLLMEndpoint).textFieldStyle(.roundedBorder)
                TextField("Model name", text: $localLLMModel).textFieldStyle(.roundedBorder)

                HStack {
                    Button {
                        refreshOllamaModels()
                    } label: {
                        Label(isRefreshingModels ? "Checking…" : "Discover Ollama models", systemImage: "arrow.clockwise")
                    }
                    .disabled(isRefreshingModels)
                    Spacer()
                    Button(isTestingModel ? "Testing…" : "Test connection") {
                        testLocalModel()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isTestingModel || localLLMModel.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                if !installedModels.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("INSTALLED MODELS").font(.caption.weight(.semibold))
                            .tracking(0.6).foregroundStyle(.secondary)
                        ForEach(installedModels, id: \.self) { name in
                            HStack {
                                Button {
                                    localLLMModel = name
                                    modelTestMessage = nil
                                } label: {
                                    Label(name, systemImage: localLLMModel == name ? "checkmark.circle.fill" : "circle")
                                        .font(.callout)
                                }
                                .buttonStyle(.plain)
                                Spacer()
                                if loadedModels.contains(name) {
                                    Text("LOADED").font(.caption2.weight(.semibold)).foregroundStyle(.green)
                                }
                            }
                        }
                    }
                    .padding(10).background(.background, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary))
                }
                if let message = ollamaMessage {
                    Text(message).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                }
                if let message = modelTestMessage {
                    Label(message, systemImage: message.hasPrefix("Connected") ? "checkmark.circle.fill" : "info.circle")
                        .font(.caption)
                        .foregroundStyle(message.hasPrefix("Connected") ? .green : .secondary)
                        .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
                if !loadedModels.isEmpty {
                    Text("Currently loaded: \(loadedModels.joined(separator: ", "))")
                        .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                } else if ollamaMessage != nil && !installedModels.isEmpty {
                    Text("No model is currently loaded. Ollama loads the selected model when Mockingbird sends a request.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Label("Audio and transcripts remain on this Mac. Summary and Q&A text is sent only to the model server address you configure.", systemImage: "lock.shield")
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22).frame(width: 460)
        .disabled(recorder.isPreparingSpeechAssets || recorder.isTranscribing)
    }
}
