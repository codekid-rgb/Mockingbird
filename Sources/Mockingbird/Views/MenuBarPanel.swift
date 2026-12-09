import SwiftUI

struct MenuBarPanel: View {
    @EnvironmentObject private var recorder: RecordingManager
    @EnvironmentObject private var library: SessionLibrary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Circle()
                    .fill(recorder.isRecording ? Color.red : Color.secondary)
                    .frame(width: 9, height: 9)
                Text(recorder.isRecording ? "Recording" : "Not recording")
                    .fontWeight(.semibold)
                Spacer()
            }

            if let session = recorder.currentSession {
                Text(session.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button(recorder.isRecording ? "Stop recording" : "Start recording") {
                if recorder.isRecording {
                    recorder.stopRecording()
                    library.refresh()
                } else {
                    recorder.startRecording()
                }
            }
            .keyboardShortcut(.space, modifiers: [])

            if recorder.isTranscribing {
                Label("Transcribing saved audio…", systemImage: "waveform")
                    .font(.caption)
            }
            if let message = recorder.transcriptionMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let message = recorder.errorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
            Text("\(library.sessions.count) saved sessions")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 260)
    }
}
