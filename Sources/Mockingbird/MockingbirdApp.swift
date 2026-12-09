import SwiftUI

@main
struct MockingbirdApp: App {
    @StateObject private var recorder = RecordingManager()
    @StateObject private var library = SessionLibrary()
    @StateObject private var playback = AudioPlaybackManager()

    var body: some Scene {
        WindowGroup {
            MainWindow()
                .environmentObject(recorder)
                .environmentObject(library)
                .environmentObject(playback)
                .frame(minWidth: 760, minHeight: 540)
                .task {
                    recorder.recoverInterruptedSessions()
                    library.refresh()
                }
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        MenuBarExtra {
            MenuBarPanel()
                .environmentObject(recorder)
                .environmentObject(library)
                .environmentObject(playback)
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(recorder.isRecording ? Color.red : Color.secondary)
                    .frame(width: 8, height: 8)
                Text("Mockingbird")
            }
        }
        .menuBarExtraStyle(.window)

        Settings {
            TranscriptionSettingsView()
                .environmentObject(recorder)
        }
    }
}
