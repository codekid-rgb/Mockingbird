import AppKit
import Foundation
import SwiftUI

/// Updates are built from the public Git repository on this Mac.
/// Fetching and compiling never stop or suspend an active recording.
@MainActor
final class AppUpdater: ObservableObject {
    @Published private(set) var status = "Checking the source repository…"
    @Published private(set) var remoteCommit: String?
    @Published private(set) var stagedAppURL: URL?
    @Published private(set) var isBusy = false

    func check() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let commit = try await Task.detached(priority: .utility) {
                try SourceUpdateBuilder.latestCommit()
            }.value
            let current = Bundle.main.infoDictionary?["MockingbirdGitCommit"] as? String ?? "unknown"
            remoteCommit = commit
            status = commit == current
                ? "You're running the latest source build (\(short(commit)))."
                : "Source update available: \(short(commit)). You can build it while recording."
        } catch {
            status = "Git check failed: \(error.localizedDescription)"
        }
    }

    func buildUpdate() async {
        guard !isBusy else { return }
        isBusy = true
        stagedAppURL = nil
        defer { isBusy = false }
        status = "Fetching source and building Mockingbird locally. Recording continues normally…"
        do {
            let result = try await Task.detached(priority: .utility) {
                try SourceUpdateBuilder.build()
            }.value
            stagedAppURL = result.appURL
            remoteCommit = result.commit
            status = "Build complete and staged (\(short(result.commit))). Your recording was not interrupted. Stop recording when convenient, then install."
        } catch {
            status = "Source build failed: \(error.localizedDescription)"
        }
    }

    func install(isRecording: Bool) {
        guard !isRecording, let stagedAppURL else { return }
        do {
            let target = Bundle.main.bundleURL
            let helper = FileManager.default.temporaryDirectory
                .appendingPathComponent("mockingbird-update-\(UUID().uuidString).sh")
            let script = """
            #!/bin/bash
            set -euo pipefail
            PID="$1"
            STAGED="$2"
            TARGET="$3"
            PARENT="$(dirname "$TARGET")"
            NAME="$(basename "$TARGET")"
            TEMP="$PARENT/.\(UUID().uuidString)-$NAME"
            BACKUP="$PARENT/.\(UUID().uuidString)-$NAME.backup"
            while kill -0 "$PID" 2>/dev/null; do sleep 1; done
            /usr/bin/ditto "$STAGED" "$TEMP"
            if [ -e "$TARGET" ]; then mv "$TARGET" "$BACKUP"; fi
            if mv "$TEMP" "$TARGET"; then
              /usr/bin/open "$TARGET"
              rm -rf "$BACKUP"
              rm -f "$0"
            else
              [ ! -e "$BACKUP" ] || mv "$BACKUP" "$TARGET"
              rm -rf "$TEMP"
              exit 1
            fi
            """
            try script.write(to: helper, atomically: true, encoding: .utf8)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = [helper.path, String(ProcessInfo.processInfo.processIdentifier), stagedAppURL.path, target.path]
            try process.run()
            NSApp.terminate(nil)
        } catch {
            status = "Could not start installer: \(error.localizedDescription)"
        }
    }

    private func short(_ value: String) -> String { String(value.prefix(10)) }
}

private enum SourceUpdateBuilder {
    struct BuildResult {
        let appURL: URL
        let commit: String
    }

    private static let repository = "https://github.com/codekid-rgb/Mockingbird.git"

    static func latestCommit() throws -> String {
        let root = supportDirectory()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let checkout = root.appendingPathComponent("Source", isDirectory: true)
        if !FileManager.default.fileExists(atPath: checkout.appendingPathComponent(".git").path) {
            try run("/usr/bin/git", ["clone", "--filter=blob:none", "--branch", "main", repository, checkout.path])
        } else {
            try run("/usr/bin/git", ["-C", checkout.path, "fetch", "--prune", "origin", "main"])
        }
        return try output("/usr/bin/git", ["-C", checkout.path, "rev-parse", "origin/main"])
    }

    static func build() throws -> BuildResult {
        let root = supportDirectory()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let checkout = root.appendingPathComponent("Source", isDirectory: true)
        if !FileManager.default.fileExists(atPath: checkout.appendingPathComponent(".git").path) {
            try run("/usr/bin/git", ["clone", "--filter=blob:none", "--branch", "main", repository, checkout.path])
        } else {
            try run("/usr/bin/git", ["-C", checkout.path, "fetch", "--prune", "origin", "main"])
        }
        try run("/usr/bin/git", ["-C", checkout.path, "checkout", "--force", "main"])
        try run("/usr/bin/git", ["-C", checkout.path, "reset", "--hard", "origin/main"])
        let commit = try output("/usr/bin/git", ["-C", checkout.path, "rev-parse", "HEAD"])

        let scratch = root.appendingPathComponent("Build", isDirectory: true)
        try? FileManager.default.removeItem(at: scratch)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        try run("/usr/bin/xcrun", ["swift", "build", "--package-path", checkout.path, "--scratch-path", scratch.path, "--configuration", "release"])

        let stagedRoot = root.appendingPathComponent("Staged", isDirectory: true)
        try FileManager.default.createDirectory(at: stagedRoot, withIntermediateDirectories: true)
        let app = stagedRoot.appendingPathComponent("Mockingbird.app", isDirectory: true)
        try? FileManager.default.removeItem(at: app)
        try FileManager.default.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: app.appendingPathComponent("Contents/Resources"), withIntermediateDirectories: true)
        let executable = scratch.appendingPathComponent("artifacts").appendingPathComponent("release").appendingPathComponent("Mockingbird")
        // SwiftPM's standard build output is under the scratch directory.
        let builtExecutable = scratch.appendingPathComponent("release/Mockingbird")
        let binary = FileManager.default.fileExists(atPath: executable.path) ? executable : builtExecutable
        guard FileManager.default.fileExists(atPath: binary.path) else {
            throw UpdateBuildError.message("Swift build succeeded but its Mockingbird executable was not found.")
        }
        try FileManager.default.copyItem(at: binary, to: app.appendingPathComponent("Contents/MacOS/Mockingbird"))
        try FileManager.default.copyItem(at: checkout.appendingPathComponent("App/Info.plist"), to: app.appendingPathComponent("Contents/Info.plist"))
        try run("/usr/libexec/PlistBuddy", ["-c", "Add :MockingbirdGitCommit string \(commit)", app.appendingPathComponent("Contents/Info.plist").path])
        return BuildResult(appURL: app, commit: commit)
    }

    private static func supportDirectory() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Mockingbird/Updates", isDirectory: true)
    }

    private static func output(_ path: String, _ arguments: [String]) throws -> String {
        let result = try execute(path, arguments)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func run(_ path: String, _ arguments: [String]) throws {
        _ = try execute(path, arguments)
    }

    private static func execute(_ path: String, _ arguments: [String]) throws -> String {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        guard process.terminationStatus == 0 else {
            throw UpdateBuildError.message(text.isEmpty ? "Command failed: \(path) \(arguments.joined(separator: " "))" : text)
        }
        return text
    }

    private enum UpdateBuildError: LocalizedError {
        case message(String)
        var errorDescription: String? {
            if case .message(let value) = self { return value }
            return nil
        }
    }
}

struct AppUpdateSettingsView: View {
    @EnvironmentObject private var recorder: RecordingManager
    @StateObject private var updater = AppUpdater()

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("Source updates", systemImage: "arrow.triangle.2.circlepath").font(.headline)
            Text("Fetch the latest main branch from GitHub and compile it on this Mac. Source checkout and compilation run in the background, so recording and live transcription continue. Installation and restart happen only when you choose, after recording stops.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(updater.isBusy ? "Working…" : "Check GitHub") {
                    Task { await updater.check() }
                }
                .disabled(updater.isBusy)
                Spacer()
                Button(updater.isBusy ? "Building…" : "Fetch & Build Update") {
                    Task { await updater.buildUpdate() }
                }
                .disabled(updater.isBusy)
                if updater.stagedAppURL != nil {
                    Button("Install & Relaunch") { updater.install(isRecording: recorder.isRecording) }
                        .buttonStyle(.borderedProminent)
                        .disabled(recorder.isRecording)
                }
            }
            Text(updater.status).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            if recorder.isRecording && updater.stagedAppURL != nil {
                Label("Update is built and staged. Recording is unaffected; stop before installing.", systemImage: "record.circle")
                    .font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
        .task { await updater.check() }
    }
}
