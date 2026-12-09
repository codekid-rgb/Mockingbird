import SwiftUI

struct MainWindow: View {
    @EnvironmentObject private var recorder: RecordingManager
    @EnvironmentObject private var library: SessionLibrary
    @State private var title = ""
    @State private var subject = ""
    @State private var searchText = ""
    @State private var selectedSessionID: UUID?

    private var filteredSessions: [LectureSession] {
        guard !searchText.isEmpty else { return library.sessions }
        return library.sessions.filter { library.matches($0, query: searchText) }
    }

    private var selectedSession: LectureSession? {
        library.sessions.first { $0.id == selectedSessionID }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedSessionID) {
                ForEach(Array(Set(filteredSessions.map(\.subject))).sorted(), id: \.self) { subjectName in
                    Section(subjectName) {
                        ForEach(filteredSessions.filter { $0.subject == subjectName }) { session in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.title).lineLimit(1)
                                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .tag(session.id)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $searchText, prompt: "Search titles, subjects, transcripts")
            .navigationTitle("Mockingbird")
            .toolbar {
                ToolbarItem {
                    Button {
                        selectedSessionID = nil
                    } label: {
                        Label("New recording", systemImage: "plus")
                    }
                    .help("Prepare a new recording")
                }
            }
        } detail: {
            if let session = selectedSession {
                sessionDetail(session)
            } else {
                recordingHome
            }
        }
        .onAppear {
            library.refresh()
            if selectedSessionID == nil {
                selectedSessionID = library.sessions.first?.id
            }
        }
    }

    private var recordingHome: some View {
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

    private func sessionDetail(_ session: LectureSession) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(session.title)
                        .font(.largeTitle.weight(.semibold))
                    Text("\(session.subject) · \(session.startedAt.formatted(date: .complete, time: .shortened))")
                        .foregroundStyle(.secondary)
                    Label(session.state.rawValue.capitalized,
                          systemImage: session.state == .completed ? "checkmark.circle" : "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let transcript = library.transcript(for: session) {
                    Menu {
                        ShareLink(item: transcript.markdown) {
                            Label("Markdown", systemImage: "doc.text")
                        }
                        if let json = transcript.json {
                            ShareLink(item: json) {
                                Label("JSON", systemImage: "curlybraces")
                            }
                        }
                        ShareLink(item: transcript.plainText) {
                            Label("Plain text", systemImage: "text.alignleft")
                        }
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .menuStyle(.borderedButton)
                }
            }

            Divider()

            if let transcript = library.transcript(for: session) {
                HStack {
                    Text("Transcript")
                        .font(.title2.weight(.semibold))
                    Spacer()
                    Text("\(transcript.segments.count) segments")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(transcript.segments) { segment in
                            HStack(alignment: .top, spacing: 12) {
                                Text(Self.timestamp(segment.startSeconds))
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 64, alignment: .trailing)
                                Text(segment.text)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            } else {
                ContentUnavailableView(
                    "Transcript not available",
                    systemImage: "text.page",
                    description: Text(session.state == .recording
                        ? "This session is still recording."
                        : "A transcript has not been generated for this session.")
                )
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private static func timestamp(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00" }
        let total = Int(seconds)
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let remainder = total % 60
        return hours > 0
            ? String(format: "%02d:%02d:%02d", hours, minutes, remainder)
            : String(format: "%02d:%02d", minutes, remainder)
    }
}
