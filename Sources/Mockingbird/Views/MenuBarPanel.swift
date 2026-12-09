import SwiftUI

struct MenuBarPanel: View {
    private static func duration(from start: Date, to end: Date) -> String {
        let total = max(0, Int(end.timeIntervalSince(start)))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%02d:%02d", minutes, seconds)
    }
    @EnvironmentObject private var recorder: RecordingManager
    @EnvironmentObject private var library: SessionLibrary
    @State private var title = ""
    @State private var subject = ""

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
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(Self.duration(from: session.startedAt, to: context.date))
                        .font(.system(.title3, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.red)
                }
            }

            if !recorder.isRecording {
                TextField("Lecture title", text: $title)
                    .textFieldStyle(.roundedBorder)
                TextField("Subject", text: $subject)
                    .textFieldStyle(.roundedBorder)
            }

            Button(recorder.isRecording ? "Stop recording" : "Start recording") {
                if recorder.isRecording {
                    recorder.stopRecording()
                    library.refresh()
                } else {
                    recorder.startRecording(
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "Untitled lecture" : title,
                        subject: subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "Unsorted" : subject
                    )
                    title = ""
                    subject = ""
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
