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
                        searchText.isEmpty ? "No classes yet" : "No matching classes",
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
                                    Button("Delete Class", systemImage: "trash", role: .destructive) {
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
                        Label("New class", systemImage: "plus")
                    }
                    .help("Prepare a new class recording")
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
        .onChange(of: recorder.currentSession?.id) { _, sessionID in
            if sessionID != nil {
                playback.stop()
                title = ""
                subject = ""
            }
        }
        .onChange(of: recorder.isTranscribing) { _, isTranscribing in
            if !isTranscribing { library.refresh() }
        }
        .confirmationDialog(
            "Delete this class?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Class", role: .destructive) {
                deletePendingSession()
            }
            Button("Cancel", role: .cancel) {
                sessionPendingDeletion = nil
            }
        } message: {
            Text("This permanently deletes the recording, transcript, notes, and class details from this Mac.")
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
            recorder.errorMessage = "Could not delete class: \(error.localizedDescription)"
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
        VStack(spacing: 22) {
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill((recorder.isRecording ? Color.red : Color.accentColor).opacity(0.10))
                        .frame(width: 88, height: 88)
                    Image(systemName: recorder.isRecording ? "waveform" : "waveform.badge.mic")
                        .font(.system(size: 36, weight: .medium))
                        .foregroundStyle(recorder.isRecording ? .red : Color.accentColor)
                }
                Text(recorder.isRecording ? "Class in progress" : "Ready for class")
                    .font(.largeTitle.weight(.semibold))
                Text(recorder.isRecording
                     ? "Your audio is being saved on this Mac."
                     : "Create a recording for today's class.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

            if let session = recorder.currentSession {
                GroupBox {
                    VStack(spacing: 12) {
                        HStack {
                            Label(session.subject, systemImage: "book.closed")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Label("Recording", systemImage: "record.circle.fill")
                                .foregroundStyle(.red)
                                .font(.caption.weight(.semibold))
                        }
                        Text(session.title)
                            .font(.title2.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text(Self.duration(from: session.startedAt, to: context.date))
                                .font(.system(size: 34, weight: .medium, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(8)
                }
                .frame(maxWidth: 460)
            } else {
                GroupBox("New class") {
                    VStack(spacing: 12) {
                        TextField("Class name (optional)", text: $title)
                            .textFieldStyle(.roundedBorder)
                        TextField("Subject (optional)", text: $subject)
                            .textFieldStyle(.roundedBorder)
                    }
                    .padding(8)
                }
                .frame(maxWidth: 460)
            }

            Button {
                if recorder.isRecording {
                    recorder.stopRecording()
                    library.refresh()
                } else {
                    recorder.startRecording(
                        title: title.isEmpty ? "Untitled class" : title,
                        subject: subject.isEmpty ? "Unsorted" : subject
                    )
                }
            } label: {
                Label(recorder.isRecording ? "Stop recording" : "Start recording",
                      systemImage: recorder.isRecording ? "stop.fill" : "record.circle")
                    .font(.headline)
                    .frame(minWidth: 190, minHeight: 30)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(recorder.isRecording ? .red : .accentColor)

            if let message = recorder.errorMessage ?? library.storageError {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: 460, alignment: .leading)
                    .textSelection(.enabled)
            }

            if recorder.isTranscribing || recorder.isPreparingSpeechAssets {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text(recorder.isPreparingSpeechAssets
                         ? "Preparing offline speech recognition…"
                         : "Transcribing class audio…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else if !recorder.isRecording {
                Button {
                    recorder.prepareSpeechAssets()
                } label: {
                    Label(
                        recorder.speechAssetsReady ? "Offline speech recognition is ready" : "Prepare offline speech recognition",
                        systemImage: recorder.speechAssetsReady ? "checkmark.circle" : "arrow.down.circle"
                    )
                }
                .buttonStyle(.borderless)
                .disabled(recorder.speechAssetsReady)
            }

            if let status = recorder.transcriptionMessage {
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }

            Label("Audio and transcripts stay on this Mac", systemImage: "lock.shield")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private func sessionDetail(_ session: LectureSession) -> some View {
        ScrollView {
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
                        Button("Show class files in Finder", systemImage: "folder") {
                            NSWorkspace.shared.activateFileViewerSelecting([directoryURL])
                        }
                    }
                    if !library.notes(for: session).isEmpty {
                        ShareLink(item: library.notes(for: session)) {
                            Label("Class notes as Markdown", systemImage: "note.text")
                        }
                    }
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .menuStyle(.borderedButton)
            }

            GroupBox("Class details") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Class name", text: $editedTitle)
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
                            if updated.title.isEmpty { updated.title = "Untitled class" }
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
                GroupBox("Class audio") {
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

            GroupBox("Class notes") {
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
                .frame(maxHeight: 360)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ContentUnavailableView(
                        "Transcript not available",
                        systemImage: "text.page",
                        description: Text(session.state == .recording
                            ? "This class is still recording."
                            : "A transcript has not been generated for this class.")
                    )
                    if recorder.isTranscribing || recorder.isPreparingSpeechAssets {
                        ProgressView(recorder.isPreparingSpeechAssets
                                     ? "Preparing speech recognition…"
                                     : "Transcribing class audio…")
                            .frame(maxWidth: .infinity)
                    }
                    if let status = recorder.transcriptionMessage {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    if session.state != .recording, library.audioURL(for: session) != nil {
                        Button {
                            recorder.retryTranscription(for: session)
                        } label: {
                            Label("Retry transcription", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(recorder.isTranscribing || recorder.isPreparingSpeechAssets)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Spacer(minLength: 0)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
