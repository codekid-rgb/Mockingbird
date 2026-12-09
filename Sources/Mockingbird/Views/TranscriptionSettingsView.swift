import SwiftUI

struct TranscriptionSettingsView: View {
    @EnvironmentObject private var recorder: RecordingManager

    var body: some View {
        Form {
            Picker("Speech recognition language", selection: $recorder.transcriptionLocaleIdentifier) {
                Text("English (Canada)").tag("en-CA")
                Text("English (United States)").tag("en-US")
                Text("French (Canada)").tag("fr-CA")
            }
            Text("The selected language is used for new and retried transcripts. Prepare speech recognition after changing languages to make sure its on-device assets are installed.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(width: 390)
        .disabled(recorder.isPreparingSpeechAssets || recorder.isTranscribing)
    }
}
