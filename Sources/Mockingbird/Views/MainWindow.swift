import AppKit
import SwiftUI

struct MainWindow: View {
    @EnvironmentObject private var recorder: RecordingManager
    @EnvironmentObject private var library: SessionLibrary
    @EnvironmentObject private var playback: AudioPlaybackManager
    @State private var title = ""
    @State private var subject = ""
    @State private var searchText = ""
    @State private var selectedSessionID: UUID?
    @State private var editedTitle = ""
    @State private var editedSubject = ""
    @State private var metadataMessage: String?
    @State private var sessionNotes = ""
    @State private var notesMessage: String?
    @State private var sessionPendingDeletion: LectureSession?
    @State private var showDeleteConfirmation = false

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
                if filteredSessions.isEmpty {
                    ContentUnavailableView(
                        searchText.isEmpty ? "No lectures yet" : "No matching lectures",
                        systemImage: searchText.isEmpty ? "waveform" : "magnifyingglass",
                        description: Text(searchText.isEmpty
                            ? "Start a recording and it will appear here."
                            : "Try another title, subject, or phrase from a transcript.")
                    )
                } else {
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
                                .contextMenu {
                                    Button("Delete Lecture", systemImage: "trash", role: .destructive) {
                                        sessionPendingDeletion = session
                                        showDeleteConfirmation = true
                                    }
                                    .disabled(session.state == .recording || recorder.isTranscribing)
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $searchText, prompt: "Search titles, subjects, notes, transcripts")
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
        .onChange(of: selectedSessionID) { _, _ in
            playback.stop()
            loadSessionDraft()
        }
        .onChange(of: recorder.isTranscribing) { _, isTranscribing in
            if !isTranscribing { library.refresh() }
        }
        .confirmationDialog(
            "Delete this lecture?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Lecture", role: .destructive) {
                deletePendingSession()
            }
            Button("Cancel", role: .cancel) {
                sessionPendingDeletion = nil
            }
        } message: {
            Text("This permanently deletes the recording, transcript, notes, and lecture details from this Mac.")
        }
    }

    private func deletePendingSession() {
        guard let session = sessionPendingDeletion,
              session.state != .recording,
              !recorder.isTranscribing else { return }
        if let audioURL = library.audioURL(for: session), playback.audioURL == audioURL {
            playback.stop()
        }
        do {
            try library.delete(session)
            if selectedSessionID == session.id {
                selectedSessionID = nil
            }
            sessionPendingDeletion = nil
        } catch {
            recorder.errorMessage = "Could not delete lecture: \(error.localizedDescription)"
            sessionPendingDeletion = nil
        }
    }

    private func loadSessionDraft() {
        guard let session = selectedSession else {
            editedTitle = ""
            editedSubject = ""
            sessionNotes = ""
            metadataMessage = nil
            notesMessage = nil
            return
        }
        editedTitle = session.title
        editedSubject = session.subject
        sessionNotes = library.notes(for: session)
        metadataMessage = nil
        notesMessage = nil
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
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(Self.duration(from: session.startedAt, to: context.date))
                        .font(.system(.title3, design: .monospaced))
                        .foregroundStyle(.red)
                        .monospacedDigit()
                }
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
            if let message = recorder.errorMessage {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            }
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
                Menu {
                    if let transcript = library.transcript(for: session) {
                        ShareLink(item: transcript.markdown) {
                            Label("Transcript as Markdown", systemImage: "doc.text")
                        }
                        if let json = transcript.json {
                            ShareLink(item: json) {
                                Label("Transcript as JSON", systemImage: "curlybraces")
                            }
                        }
                        ShareLink(item: transcript.plainText) {
                            Label("Transcript as plain text", systemImage: "text.alignleft")
                        }
                    }
                    if let audioURL = library.audioURL(for: session) {
                        ShareLink(item: audioURL) {
                            Label("Original audio", systemImage: "waveform")
                        }
                    }
                    if let directoryURL = library.directoryURL(for: session) {
                        Button("Show lecture files in Finder", systemImage: "folder") {
                            NSWorkspace.shared.activateFileViewerSelecting([directoryURL])
                        }
                    }
                    if !library.notes(for: session).isEmpty {
                        ShareLink(item: library.notes(for: session)) {
                            Label("Lecture notes as Markdown", systemImage: "note.text")
                        }
                    }
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .menuStyle(.borderedButton)
            }

            GroupBox("Lecture details") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Lecture title", text: $editedTitle)
                    TextField("Subject", text: $editedSubject)
                    HStack {
                        Text("Recorded")
                        Spacer()
                        Text(session.startedAt.formatted(date: .long, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                    if let endedAt = session.endedAt {
                        HStack {
                            Text("Duration")
                            Spacer()
                            Text(Self.duration(from: session.startedAt, to: endedAt))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    HStack {
                        Spacer()
                        if let metadataMessage {
                            Text(metadataMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Button("Save details") {
                            var updated = session
                            updated.title = editedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                            updated.subject = editedSubject.trimmingCharacters(in: .whitespacesAndNewlines)
                            if updated.title.isEmpty { updated.title = "Untitled lecture" }
                            if updated.subject.isEmpty { updated.subject = "Unsorted" }
                            do {
                                try library.update(updated)
                                metadataMessage = "Saved"
                            } catch {
                                metadataMessage = "Could not save: \(error.localizedDescription)"
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .textFieldStyle(.roundedBorder)
            }

            if let audioURL = library.audioURL(for: session) {
                GroupBox("Recording") {
                    VStack(spacing: 10) {
                        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                            VStack(spacing: 6) {
                                Slider(
                                    value: Binding(
                                        get: { playback.currentTime },
                                        set: { playback.seek(to: $0) }
                                    ),
                                    in: 0...max(playback.duration, 1)
                                )
                                HStack {
                                    Text(Self.timestamp(playback.currentTime))
                                    Spacer()
                                    Text(Self.timestamp(playback.duration))
                                }
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                            }
                        }
                        HStack {
                            Button {
                                playback.toggle(url: audioURL)
                            } label: {
                                Label(
                                    playback.isPlaying && playback.audioURL == audioURL ? "Pause" : "Play",
                                    systemImage: playback.isPlaying && playback.audioURL == audioURL ? "pause.fill" : "play.fill"
                                )
                            }
                            .buttonStyle(.borderedProminent)
                            Menu {
                                ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                                    Button(String(format: "%.2g×", rate)) {
                                        playback.setPlaybackRate(Float(rate))
                                    }
                                }
                            } label: {
                                Label(String(format: "%.2g×", playback.playbackRate), systemImage: "speedometer")
                            }
                            .help("Playback speed")
                            Spacer()
                            if let message = playback.errorMessage {
                                Text(message)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            GroupBox("Lecture notes") {
                VStack(alignment: .leading, spacing: 10) {
                    TextEditor(text: $sessionNotes)
                        .font(.body)
                        .frame(minHeight: 140)
                    HStack {
                        Text("Saved separately from the original transcript")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let notesMessage {
                            Text(notesMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Button("Save notes") {
                            do {
                                try library.saveNotes(sessionNotes, for: session)
                                notesMessage = "Saved"
                            } catch {
                                notesMessage = "Could not save: \(error.localizedDescription)"
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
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
                                if let audioURL = library.audioURL(for: session) {
                                    Button(Self.timestamp(segment.startSeconds)) {
                                        playback.seek(to: segment.startSeconds, in: audioURL)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 64, alignment: .trailing)
                                    .help("Jump to this point in the recording")
                                } else {
                                    Text(Self.timestamp(segment.startSeconds))
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 64, alignment: .trailing)
                                }
                                Text(segment.text)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ContentUnavailableView(
                        "Transcript not available",
                        systemImage: "text.page",
                        description: Text(session.state == .recording
                            ? "This session is still recording."
                            : "A transcript has not been generated for this session.")
                    )
                    if session.state != .recording, library.audioURL(for: session) != nil {
                        Button {
                            recorder.retryTranscription(for: session)
                        } label: {
                            Label("Retry transcription", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(recorder.isTranscribing)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    private static func duration(from start: Date, to end: Date) -> String {
        let total = max(0, Int(end.timeIntervalSince(start)))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        return hours > 0
            ? String(format: "%d hr %02d min", hours, minutes)
            : String(format: "%d min %02d sec", minutes, seconds)
    }
}
