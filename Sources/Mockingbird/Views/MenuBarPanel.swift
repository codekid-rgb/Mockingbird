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
    @EnvironmentObject private var playback: AudioPlaybackManager
    @State private var title = ""
    @State private var subject = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                MockingbirdBrandMark(size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Mockingbird")
                        .font(.headline)
                    Text("Quick class capture")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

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
                TextField("Class name", text: $title)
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
                            ? "Untitled class" : title,
                        subject: subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "Unsorted" : subject
                    )
                }
            }
            if recorder.isTranscribing {
                Label("Transcribing saved audio…", systemImage: "waveform")
                    .font(.caption)
            }

            if !recorder.speechAssetsReady && !recorder.isPreparingSpeechAssets && !recorder.isRecording {
                Button {
                    recorder.prepareSpeechAssets()
                } label: {
                    Label("Prepare speech recognition", systemImage: "arrow.down.circle")
                }
                .buttonStyle(.borderless)
            } else if recorder.isPreparingSpeechAssets {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Preparing speech recognition…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if recorder.isRecording {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Live transcript", systemImage: "waveform")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        if recorder.isLiveTranscribing {
                            ProgressView().controlSize(.mini)
                        }
                    }
                    if recorder.liveTranscript.isEmpty {
                        Text(recorder.liveTranscriptionMessage ?? "Waiting for speech…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ScrollView {
                            Text(String(recorder.liveTranscript.suffix(2_000)))
                                .font(.caption)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 130)
                    }
                    if let message = recorder.liveTranscriptionMessage {
                        Text(message)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(10)
                .background(.background, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary))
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
            Text("\(library.sessions.count) saved classes")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 280)
        .onChange(of: recorder.currentSession?.id) { _, sessionID in
            if sessionID != nil {
                playback.stop()
                title = ""
                subject = ""
            }
        }
    }
}
