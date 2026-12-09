import SwiftUI

struct MainWindow: View {
    @EnvironmentObject private var recorder: RecordingManager
    @EnvironmentObject private var library: SessionLibrary
    @State private var title = ""
    @State private var subject = ""

    var body: some View {
        NavigationSplitView {
            List {
                Section("Library") {
                    Label("All lectures", systemImage: "waveform")
                    Label("Subjects", systemImage: "books.vertical")
                    Label("Resources", systemImage: "folder")
                }
                Section("Recent") {
                    ForEach(library.sessions.prefix(12)) { session in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(session.title).lineLimit(1)
                            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Mockingbird")
        } detail: {
            VStack(spacing: 18) {
                Image(systemName: recorder.isRecording ? "waveform.circle.fill" : "waveform.circle")
                    .font(.system(size: 54))
                    .foregroundColor(recorder.isRecording ? .red : .secondary)
                Text(recorder.isRecording ? "Recording lecture" : "Ready to record")
                    .font(.title2.weight(.semibold))
                if let session = recorder.currentSession {
                    Text(session.subject + " · " + session.title)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 10) {
                        TextField("Lecture title (optional)", text: $title)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 320)
                        TextField("Subject (optional)", text: $subject)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 320)
                    }
                }
                Button {
                    if recorder.isRecording {
                        recorder.stopRecording()
                        library.refresh()
                    } else {
                        recorder.startRecording(
                            title: title.isEmpty ? "Untitled lecture" : title,
                            subject: subject.isEmpty ? "Unsorted" : subject
                        )
                    }
                } label: {
                    Label(recorder.isRecording ? "Stop recording" : "Start recording",
                          systemImage: recorder.isRecording ? "stop.fill" : "record.circle")
                        .frame(minWidth: 180)
                }
                .buttonStyle(.borderedProminent)
                .tint(recorder.isRecording ? .red : .accentColor)

                if let message = recorder.errorMessage ?? library.storageError {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .frame(maxWidth: 460)
                }

                if !recorder.isRecording && !recorder.isTranscribing && !recorder.isPreparingSpeechAssets {
                    Button("Prepare speech recognition for offline use") {
                        recorder.prepareSpeechAssets()
                    }
                    .buttonStyle(.bordered)
                    .disabled(recorder.speechAssetsReady)
                }
                if recorder.isTranscribing || recorder.isPreparingSpeechAssets {
                    ProgressView()
                        .controlSize(.small)
                }
                if let status = recorder.transcriptionMessage {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                }

                Divider().frame(maxWidth: 420)
                Text("Audio and transcripts stay on this Mac. Speech recognition uses Apple's on-device SpeechAnalyzer.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(28)
        }
    }
}
