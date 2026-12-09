import AppKit
import SwiftUI

private enum ClassDetailSection: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case notes = "Notes"
    case transcript = "Transcript"
    case summary = "AI Summary"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .overview: "slider.horizontal.3"
        case .notes: "note.text"
        case .transcript: "text.alignleft"
        case .summary: "sparkles"
        }
    }
}

struct MainWindow: View {
    @EnvironmentObject private var recorder: RecordingManager
    @EnvironmentObject private var library: SessionLibrary
    @EnvironmentObject private var playback: AudioPlaybackManager

    @State private var title = ""
    @State private var subject = ""
    @State private var searchText = ""
    @State private var selectedSessionID: UUID?
    @State private var selectedSection: ClassDetailSection = .overview
    @State private var editedTitle = ""
    @State private var editedSubject = ""
    @State private var metadataMessage: String?
    @State private var sessionNotes = ""
    @State private var notesMessage: String?
    @State private var transcriptSearch = ""
    @State private var sessionPendingDeletion: LectureSession?
    @State private var showDeleteConfirmation = false
    @State private var showStudyAssistant = false
    @State private var isGeneratingSummary = false
    @State private var summaryMessage: String?
    @State private var summaryOutput = ""
    @State private var showSpeakerRename = false
    @State private var speakerRenameDraft = ""
    @State private var speakerRenameOriginalLabel: String?
    @State private var speakerRenameSessionID: UUID?

    private var filteredSessions: [LectureSession] {
        guard !searchText.isEmpty else { return library.sessions }
        return library.sessions.filter { library.matches($0, query: searchText) }
    }

    private var selectedSession: LectureSession? {
        library.sessions.first { $0.id == selectedSessionID }
    }

    private var transcribedCount: Int {
        library.sessions.filter { library.transcript(for: $0) != nil }.count
    }

    private func installApplicationIcon() {
        let renderer = ImageRenderer(content: MockingbirdBrandMark(size: 512))
        renderer.scale = 2
        if let image = renderer.cgImage {
            NSApp.applicationIconImage = NSImage(
                cgImage: image,
                size: NSSize(width: 512, height: 512)
            )
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            if let session = selectedSession {
                classDetail(session)
            } else {
                dashboard
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onAppear {
            installApplicationIcon()
            library.refresh()
        }
        .onChange(of: selectedSessionID) { _, _ in
            playback.stop()
            selectedSection = .overview
            transcriptSearch = ""
            loadSessionDraft()
        }
        .onChange(of: recorder.currentSession?.id) { _, sessionID in
            if sessionID != nil {
                playback.stop()
                title = ""
                subject = ""
                selectedSessionID = nil
                library.refresh()
            } else {
                library.refresh()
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
        .sheet(isPresented: $showStudyAssistant) {
            StudyAssistantView()
                .environmentObject(library)
        }
        .alert("Rename speaker", isPresented: $showSpeakerRename) {
            TextField("Speaker name", text: $speakerRenameDraft)
            Button("Save") { saveSpeakerRename() }
            Button("Cancel", role: .cancel) {
                speakerRenameOriginalLabel = nil
                speakerRenameSessionID = nil
            }
        } message: {
            Text("This renames the speaker label across every matching segment in this class.")
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    MockingbirdBrandMark(size: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Mockingbird")
                            .font(.headline)
                        Text("Your class library")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        showStudyAssistant = true
                    } label: {
                        Image(systemName: "sparkles")
                    }
                    .buttonStyle(.borderless)
                    .help("Ask questions across your classes")
                    SettingsLink {
                        Image(systemName: "gearshape")
                    }
                    .buttonStyle(.borderless)
                    .help("Speech and AI settings")
                }

                Button {
                    selectedSessionID = nil
                    selectedSection = .overview
                } label: {
                    Label("New class", systemImage: "plus")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut("n", modifiers: .command)

                HStack(spacing: 8) {
                    Label("\(library.sessions.count)", systemImage: "folder")
                    Spacer()
                    Label("\(transcribedCount) transcribed", systemImage: "text.quote")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(14)

            Divider()

            List(selection: $selectedSessionID) {
                if filteredSessions.isEmpty {
                    ContentUnavailableView(
                        searchText.isEmpty ? "No classes yet" : "No matches",
                        systemImage: searchText.isEmpty ? "books.vertical" : "magnifyingglass",
                        description: Text(searchText.isEmpty
                            ? "Your recordings will appear here."
                            : "Try another title, subject, or phrase.")
                    )
                    .listRowSeparator(.hidden)
                } else {
                    ForEach(Array(Set(filteredSessions.map(\.subject))).sorted(), id: \.self) { subjectName in
                        Section(subjectName) {
                            ForEach(filteredSessions.filter { $0.subject == subjectName }) { session in
                                classRow(session)
                                    .tag(session.id)
                                    .contextMenu {
                                        Button("Open class", systemImage: "arrow.up.right") {
                                            selectedSessionID = session.id
                                        }
                                        Button("Show in Finder", systemImage: "folder") {
                                            if let url = library.directoryURL(for: session) {
                                                NSWorkspace.shared.activateFileViewerSelecting([url])
                                            }
                                        }
                                        Divider()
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
            .searchable(text: $searchText, prompt: "Search classes, notes, transcripts")
        }
        .frame(minWidth: 230)
    }

    private func classRow(_ session: LectureSession) -> some View {
        let stateSymbol = session.state == .completed
            ? "checkmark.circle.fill"
            : session.state == .recording ? "record.circle.fill" : "exclamationmark.circle"
        let stateColor: Color = session.state == .completed
            ? .green
            : session.state == .recording ? .red : .secondary
        return HStack(spacing: 9) {
            Image(systemName: stateSymbol)
                .foregroundStyle(stateColor)
                .font(.callout)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if library.transcript(for: session) != nil {
                Image(systemName: "text.alignleft")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .help("Transcript available")
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(recorder.isRecording ? "Class in progress" : "Welcome to Mockingbird")
                            .font(.largeTitle.weight(.bold))
                        Text(recorder.isRecording
                             ? "Your recording is safely being saved on this Mac."
                             : "Capture a class, keep your notes together, and find what you need later.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        showStudyAssistant = true
                    } label: {
                        Label("Ask your classes", systemImage: "sparkles")
                    }
                    .buttonStyle(.bordered)
                    Image(systemName: recorder.isRecording ? "waveform" : "waveform.badge.mic")
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(recorder.isRecording ? Color.red : Color.accentColor)
                        .frame(width: 76, height: 76)
                        .background((recorder.isRecording ? Color.red : Color.accentColor).opacity(0.10),
                                    in: RoundedRectangle(cornerRadius: 20))
                }

                // Keep source updates discoverable on the main screen, not only in Settings.
                AppUpdateSettingsView()

                if !recorder.isRecording {
                    speechAssetsPanel
                }

                HStack(spacing: 12) {
                    statCard(title: "Classes", value: "\(library.sessions.count)", symbol: "books.vertical")
                    statCard(title: "Transcripts", value: "\(transcribedCount)", symbol: "text.quote")
                    statCard(title: "Subjects", value: "\(Set(library.sessions.map(\.subject)).count)", symbol: "square.grid.2x2")
                }

                if recorder.isRecording, let session = recorder.currentSession {
                    recordingCard(session)
                } else {
                    newClassCard
                }

                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Recent classes")
                            .font(.title2.weight(.semibold))
                        Text("Pick up where you left off")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("View all") {
                        searchText = ""
                        if let first = library.sessions.first {
                            selectedSessionID = first.id
                        }
                    }
                    .disabled(library.sessions.isEmpty)
                }

                if library.sessions.isEmpty {
                    ContentUnavailableView(
                        "Your library starts here",
                        systemImage: "waveform.badge.plus",
                        description: Text("Create your first class recording above. It will be organized here automatically.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(library.sessions.prefix(6))) { session in
                            Button {
                                selectedSessionID = session.id
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "waveform")
                                        .font(.title3)
                                        .foregroundStyle(.tint)
                                        .frame(width: 40, height: 40)
                                        .background(Color.accentColor.opacity(0.10),
                                                    in: RoundedRectangle(cornerRadius: 10))
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(session.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text("\(session.subject) · \(session.startedAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if session.id != library.sessions.prefix(6).last?.id {
                                Divider().padding(.leading, 60)
                            }
                        }
                    }
                    .background(.background, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))
                }

                if let message = recorder.errorMessage ?? library.storageError {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }

            }
            .padding(28)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var newClassCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 9) {
                Image(systemName: "record.circle")
                    .foregroundStyle(.tint)
                Text("Start a new class")
                    .font(.headline)
                Spacer()
                Text("ON THIS MAC")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Class name")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("e.g. Physics — forces", text: $title)
                        .textFieldStyle(.roundedBorder)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text("Subject")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("e.g. Physics", text: $subject)
                        .textFieldStyle(.roundedBorder)
                }
            }

            HStack {
                Label("Local audio", systemImage: "lock.shield")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    recorder.startRecording(
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "Untitled class" : title,
                        subject: subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "Unsorted" : subject
                    )
                } label: {
                    Label("Start recording", systemImage: "record.circle.fill")
                        .frame(minWidth: 150)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(18)
        .background(Color.accentColor.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.accentColor.opacity(0.16)))
    }

    private func recordingCard(_ session: LectureSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("RECORDING NOW", systemImage: "record.circle.fill")
                    .font(.caption.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(.red)
                Spacer()
                Circle().fill(.red).frame(width: 8, height: 8)
            }
            Text(session.title)
                .font(.title2.weight(.semibold))
            Text(session.subject)
                .foregroundStyle(.secondary)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(Self.duration(from: session.startedAt, to: context.date))
                    .font(.system(size: 38, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.red)
            }
            if !recorder.liveTranscript.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Label("LIVE TRANSCRIPT", systemImage: "waveform")
                            .font(.caption.weight(.bold))
                            .tracking(0.7)
                        Spacer()
                        if recorder.isLiveTranscribing { ProgressView().controlSize(.mini) }
                    }
                    ScrollView {
                        Text(recorder.liveTranscript)
                            .font(.callout)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 2)
                    }
                    .frame(maxHeight: 280)
                    if let message = recorder.liveTranscriptionMessage {
                        Text(message).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(.background, in: RoundedRectangle(cornerRadius: 11))
            } else if let message = recorder.liveTranscriptionMessage {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Text("Keep Mockingbird open while recording.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    recorder.stopRecording()
                    library.refresh()
                } label: {
                    Label("Stop recording", systemImage: "stop.fill")
                        .frame(minWidth: 145)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(18)
        .background(Color.red.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.red.opacity(0.20)))
    }

    private var speechAssetsPanel: some View {
        HStack(spacing: 12) {
            Image(systemName: recorder.speechAssetsReady ? "checkmark.seal.fill" : "waveform.badge.mic")
                .font(.title2)
                .foregroundStyle(recorder.speechAssetsReady ? .green : .secondary)
                .frame(width: 42, height: 42)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 3) {
                Text("Get ready for class: speech recognition")
                    .font(.subheadline.weight(.semibold))
                Text(recorder.isPreparingSpeechAssets
                     ? "Preparing language assets…"
                     : recorder.speechAssetsReady
                        ? "Ready to create transcripts on this Mac."
                        : "Download the speech model now so transcripts can be created after class, even when offline.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))
    }

    private func statCard(title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(.tint)
            Text(value)
                .font(.system(size: 27, weight: .semibold, design: .rounded))
                .contentTransition(.numericText())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(.quaternary))
    }

    private func classDetail(_ session: LectureSession) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(session.title)
                            .font(.title2.weight(.bold))
                            .lineLimit(2)
                        stateBadge(session)
                    }
                    Text("\(session.subject)  ·  \(session.startedAt.formatted(date: .complete, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    exportMenu(for: session)
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .menuStyle(.borderedButton)

                Menu {
                    if let url = library.directoryURL(for: session) {
                        Button("Show class files in Finder", systemImage: "folder") {
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                    }
                    Button("Delete class…", systemImage: "trash", role: .destructive) {
                        sessionPendingDeletion = session
                        showDeleteConfirmation = true
                    }
                    .disabled(session.state == .recording || recorder.isTranscribing)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                }
                .menuStyle(.borderlessButton)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)

            Divider()

            HStack(spacing: 4) {
                ForEach(ClassDetailSection.allCases) { section in
                    Button {
                        selectedSection = section
                    } label: {
                        Label(section.rawValue, systemImage: section.symbol)
                            .font(.subheadline.weight(selectedSection == section ? .semibold : .regular))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(selectedSection == section ? Color.accentColor : Color.secondary)
                            .background(selectedSection == section ? Color.accentColor.opacity(0.10) : .clear,
                                        in: RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 24)
            .padding(.vertical, 12)

            Group {
                switch selectedSection {
                case .overview:
                    overviewSection(session)
                case .notes:
                    notesSection(session)
                case .transcript:
                    transcriptSection(session)
                case .summary:
                    summarySection(session)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func stateBadge(_ session: LectureSession) -> some View {
        let isCompleted = session.state == .completed
        return Label(isCompleted ? "Saved" : session.state.rawValue.capitalized,
                     systemImage: isCompleted ? "checkmark.circle.fill" : "clock")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(isCompleted ? .green : .secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((isCompleted ? Color.green : Color.secondary).opacity(0.10),
                        in: Capsule())
    }

    @ViewBuilder
    private func exportMenu(for session: LectureSession) -> some View {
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
        if !library.notes(for: session).isEmpty {
            ShareLink(item: library.notes(for: session)) {
                Label("Class notes as Markdown", systemImage: "note.text")
            }
        }
        if let summary = library.summary(for: session) {
            ShareLink(item: summary) {
                Label("AI summary as Markdown", systemImage: "sparkles")
            }
        }
    }

    private func overviewSection(_ session: LectureSession) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let message = recorder.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }

                sectionHeading("Class details", subtitle: "Edit the information attached to this recording.")
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Class name").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            TextField("Class name", text: $editedTitle)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Subject").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            TextField("Subject", text: $editedSubject)
                        }
                    }
                    HStack {
                        Label(session.startedAt.formatted(date: .long, time: .shortened), systemImage: "calendar")
                        Spacer()
                        if let end = session.endedAt {
                            Label(Self.duration(from: session.startedAt, to: end), systemImage: "clock")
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
                    if let metadataMessage {
                        Text(metadataMessage).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(16)
                .background(.background, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))

                if let audioURL = library.audioURL(for: session) {
                    audioPlayerCard(audioURL)
                }

                if let transcript = library.transcript(for: session) {
                    HStack {
                        Label("Transcript ready", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        Spacer()
                        Text("\(transcript.segments.count) segments")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Open transcript") { selectedSection = .transcript }
                        Button("AI summary") { selectedSection = .summary }
                    }
                    .padding(14)
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
                } else {
                    transcriptionStatusCard(for: session)
                }

                HStack(spacing: 12) {
                    Button {
                        selectedSection = .notes
                    } label: {
                        Label("Open class notes", systemImage: "note.text")
                    }
                    .buttonStyle(.bordered)
                    Button {
                        selectedSection = .transcript
                    } label: {
                        Label("View transcript", systemImage: "text.alignleft")
                    }
                    .buttonStyle(.bordered)
                    .disabled(library.transcript(for: session) == nil)
                }
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    private func audioPlayerCard(_ audioURL: URL) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("Class audio", subtitle: "Listen back, adjust speed, or jump to a moment.")
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                VStack(spacing: 6) {
                    Slider(
                        value: Binding(
                            get: { playback.audioURL == audioURL ? playback.currentTime : 0 },
                            set: { playback.seek(to: $0, in: audioURL) }
                        ),
                        in: 0...max(playback.audioURL == audioURL ? playback.duration : 1, 1)
                    )
                    HStack {
                        Text(Self.timestamp(playback.audioURL == audioURL ? playback.currentTime : 0))
                        Spacer()
                        Text(Self.timestamp(playback.audioURL == audioURL ? playback.duration : 0))
                    }
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 12) {
                Button {
                    playback.toggle(url: audioURL)
                } label: {
                    Label(
                        playback.isPlaying && playback.audioURL == audioURL ? "Pause" : "Play recording",
                        systemImage: playback.isPlaying && playback.audioURL == audioURL ? "pause.fill" : "play.fill"
                    )
                    .frame(minWidth: 130)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    playback.seek(to: max(0, playback.currentTime - 15), in: audioURL)
                } label: {
                    Image(systemName: "gobackward.15")
                }
                .help("Back 15 seconds")
                .disabled(playback.audioURL != audioURL)

                Button {
                    playback.seek(to: min(playback.duration, playback.currentTime + 30), in: audioURL)
                } label: {
                    Image(systemName: "goforward.30")
                }
                .help("Forward 30 seconds")
                .disabled(playback.audioURL != audioURL)

                Menu {
                    ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { rate in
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
                    Text(message).font(.caption).foregroundStyle(.red).lineLimit(2)
                }
            }
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))
    }

    private func transcriptionStatusCard(for session: LectureSession) -> some View {
        HStack(spacing: 12) {
            Image(systemName: recorder.isTranscribing ? "waveform" : "text.badge.xmark")
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: 42, height: 42)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 3) {
                Text(recorder.isDiarizing ? "Identifying speakers…" : recorder.isTranscribing ? "Creating transcript…" : "No transcript yet")
                    .font(.subheadline.weight(.semibold))
                Text(recorder.diarizationMessage ?? recorder.transcriptionMessage ?? "The original audio remains available. Prepare speech recognition or retry transcription.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if recorder.isTranscribing || recorder.isPreparingSpeechAssets {
                ProgressView().controlSize(.small)
            } else if session.state != .recording, library.audioURL(for: session) != nil {
                Button("Retry") {
                    recorder.retryTranscription(for: session)
                }
                .buttonStyle(.borderedProminent)
                .disabled(recorder.isTranscribing || recorder.isPreparingSpeechAssets)
            }
        }
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))
    }

    private func notesSection(_ session: LectureSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionHeading("Class notes", subtitle: "Your editable notes are stored separately from the original transcript.")
                Spacer()
                if let notesMessage {
                    Text(notesMessage).font(.caption).foregroundStyle(.secondary)
                }
            }
            TextEditor(text: $sessionNotes)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(.background, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                Text("\(sessionNotes.split(whereSeparator: \.isWhitespace).count) words")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !sessionNotes.isEmpty {
                    ShareLink(item: sessionNotes) {
                        Label("Export notes", systemImage: "square.and.arrow.up")
                    }
                }
                Button {
                    do {
                        try library.saveNotes(sessionNotes, for: session)
                        notesMessage = "Saved"
                    } catch {
                        notesMessage = "Could not save: \(error.localizedDescription)"
                    }
                } label: {
                    Label("Save notes", systemImage: "checkmark")
                        .frame(minWidth: 110)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
    }

    private func transcriptSection(_ session: LectureSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionHeading("Transcript", subtitle: "Select any timestamp to jump to that point in the recording.")
                Spacer()
                if let transcript = library.transcript(for: session) {
                    ShareLink(item: transcript.markdown) {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                }
            }
            if recorder.isDiarizing {
                Label("Automatically identifying speakers with the on-device model…", systemImage: "person.2")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let diarizationMessage = recorder.diarizationMessage {
                Text(diarizationMessage).font(.caption).foregroundStyle(.secondary)
            }
            if let transcript = library.transcript(for: session) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Find in transcript", text: $transcriptSearch)
                    if !transcriptSearch.isEmpty {
                        Button {
                            transcriptSearch = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(9)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))

                let matchingSegments = transcript.segments.filter {
                    transcriptSearch.isEmpty || $0.text.localizedCaseInsensitiveContains(transcriptSearch)
                }
                HStack {
                    Text("\(matchingSegments.count) of \(transcript.segments.count) segments")
                    Spacer()
                    Text("Generated \(transcript.generatedAt.formatted(date: .abbreviated, time: .shortened))")
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                if matchingSegments.isEmpty {
                    ContentUnavailableView.search(text: transcriptSearch)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(matchingSegments) { segment in
                                HStack(alignment: .top, spacing: 14) {
                                    Button(Self.timestamp(segment.startSeconds)) {
                                        if let audioURL = library.audioURL(for: session) {
                                            playback.play(from: segment.startSeconds, in: audioURL)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(.caption, design: .monospaced).weight(.medium))
                                    .foregroundStyle(.tint)
                                    .frame(width: 72, alignment: .trailing)
                                    .help("Jump to this point in the recording")
                                    Menu {
                                        Button("No speaker") { setSpeakerLabel(nil, for: segment, in: transcript, session: session) }
                                        ForEach(Array(Set(["Instructor", "Speaker 1", "Speaker 2", "Speaker 3"] + transcript.segments.compactMap(\.speakerLabel))).sorted(), id: \.self) { name in
                                            Button(name) { setSpeakerLabel(name, for: segment, in: transcript, session: session) }
                                        }
                                        if let currentLabel = segment.speakerLabel {
                                            Button("Rename \(currentLabel)…", systemImage: "pencil") {
                                                speakerRenameOriginalLabel = currentLabel
                                                speakerRenameDraft = currentLabel
                                                speakerRenameSessionID = session.id
                                                showSpeakerRename = true
                                            }
                                        }
                                    } label: {
                                        Label(segment.speakerLabel ?? "Speaker", systemImage: "person")
                                            .font(.caption2)
                                            .foregroundStyle(segment.speakerLabel == nil ? Color.secondary : Color.accentColor)
                                    }
                                    .menuStyle(.borderlessButton)
                                    Text(segment.text)
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 11)
                                Divider()
                            }
                        }
                    }
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
                }
            } else if let liveText = library.liveTranscript(for: session),
                      !liveText.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Live transcript", systemImage: "waveform")
                        .font(.headline)
                    Text(session.state == .recording
                         ? "Captions are saved continuously while this class is recording. The finalized, timestamped transcript will replace this view after recording stops."
                         : "These live captions remain available while the finalized, timestamped transcript is being prepared.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ScrollView {
                        Text(liveText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                    .frame(maxHeight: 520)
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
                }
            } else {
                ContentUnavailableView(
                    "Transcript not available",
                    systemImage: "text.page",
                    description: Text(session.state == .recording
                        ? "This class is still recording."
                        : "The original audio is preserved. Prepare speech recognition or retry transcription.")
                )
                if recorder.isTranscribing || recorder.isPreparingSpeechAssets {
                    ProgressView(recorder.isPreparingSpeechAssets
                                 ? "Preparing speech recognition…"
                                 : "Transcribing class audio…")
                } else if session.state != .recording, library.audioURL(for: session) != nil {
                    Button {
                        recorder.retryTranscription(for: session)
                    } label: {
                        Label("Retry transcription", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(recorder.isTranscribing || recorder.isPreparingSpeechAssets)
                }
                if let message = recorder.transcriptionMessage {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(24)
    }

    private func summarySection(_ session: LectureSession) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                sectionHeading("AI class summary", subtitle: "Generated locally from this class transcript. The original transcript and audio remain unchanged.")
                Spacer()
                if isGeneratingSummary {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        generateSummary(for: session)
                    } label: {
                        Label(library.summary(for: session) == nil ? "Generate summary" : "Regenerate", systemImage: "sparkles")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(library.transcript(for: session) == nil)
                }
            }
            if isGeneratingSummary {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(summaryMessage ?? "Generating summary…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ScrollView {
                        Text(summaryOutput.isEmpty ? "Waiting for the first response from the local model…" : summaryOutput)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                    }
                    .frame(minHeight: 180, maxHeight: 560)
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
                }
            } else if let summary = library.summary(for: session) {
                HStack {
                    Spacer()
                    ShareLink(item: summary) {
                        Label("Export summary", systemImage: "square.and.arrow.up")
                    }
                }
                ScrollView {
                    Text(summary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                }
                .background(.background, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
            } else {
                ContentUnavailableView(
                    "No summary yet",
                    systemImage: "sparkles",
                    description: Text(library.transcript(for: session) == nil
                        ? "Create a transcript first. Summaries are generated from the saved transcript."
                        : "Generate a structured study summary using your local language model.")
                )
            }
            if let summaryMessage {
                Text(summaryMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            if !isGeneratingSummary,
               !summaryOutput.isEmpty,
               summaryMessage != "Saved locally as summary.md." {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Partial model output")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ScrollView {
                        Text(summaryOutput)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                    }
                    .frame(maxHeight: 360)
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(24)
    }

    private func generateSummary(for session: LectureSession) {
        guard let transcript = library.transcript(for: session), !isGeneratingSummary else { return }
        isGeneratingSummary = true
        summaryOutput = ""
        summaryMessage = "Connecting to the local model…"
        Task {
            do {
                let summary = try await LocalLanguageModelService().summarize(
                    transcript.plainText,
                    title: session.title,
                    subject: session.subject,
                    onUpdate: { status, output in
                        summaryMessage = status
                        summaryOutput = output
                    }
                )
                try library.saveSummary(summary, for: session)
                summaryOutput = summary
                summaryMessage = "Saved locally as summary.md."
            } catch {
                summaryMessage = "\(error.localizedDescription) Check that Ollama is running and the configured model is installed."
            }
            isGeneratingSummary = false
        }
    }

    private func saveSpeakerRename() {
        let newLabel = speakerRenameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newLabel.isEmpty,
              let originalLabel = speakerRenameOriginalLabel,
              let sessionID = speakerRenameSessionID,
              let session = library.sessions.first(where: { $0.id == sessionID }),
              var transcript = library.transcript(for: session) else {
            speakerRenameOriginalLabel = nil
            speakerRenameSessionID = nil
            return
        }
        for index in transcript.segments.indices where transcript.segments[index].speakerLabel == originalLabel {
            transcript.segments[index].speakerLabel = newLabel
        }
        do {
            try library.saveTranscript(transcript, for: session)
        } catch {
            recorder.errorMessage = "Could not rename speaker: \(error.localizedDescription)"
        }
        speakerRenameOriginalLabel = nil
        speakerRenameSessionID = nil
    }

    private func setSpeakerLabel(_ label: String?, for segment: TranscriptSegment,
                                 in transcript: TranscriptDocument, session: LectureSession) {
        var updated = transcript
        guard let index = updated.segments.firstIndex(where: { $0.id == segment.id }) else { return }
        updated.segments[index].speakerLabel = label
        do {
            try library.saveTranscript(updated, for: session)
        } catch {
            recorder.errorMessage = "Could not save speaker label: \(error.localizedDescription)"
        }
    }

    private func sectionHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.title2.weight(.semibold))
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func loadSessionDraft() {
        guard let session = selectedSession else {
            editedTitle = ""
            editedSubject = ""
            sessionNotes = ""
            metadataMessage = nil
            notesMessage = nil
            summaryMessage = nil
            summaryOutput = ""
            return
        }
        editedTitle = session.title
        editedSubject = session.subject
        sessionNotes = library.notes(for: session)
        metadataMessage = nil
        notesMessage = nil
        summaryMessage = nil
        summaryOutput = ""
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
