import AppKit
import CryptoKit
import Foundation
import SwiftUI

@MainActor
final class AppUpdater: ObservableObject {
    @Published private(set) var status = "Checking GitHub releases…"
    @Published private(set) var availableVersion: String?
    @Published private(set) var stagedAppURL: URL?
    @Published private(set) var isBusy = false

    private struct Release: Decodable {
        let tag_name: String
        let assets: [Asset]
    }
    private struct Asset: Decodable {
        let name: String
        let browser_download_url: URL
    }

    func check() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let release = try await latestRelease()
            let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
            let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
            availableVersion = isNewer(version, than: current) ? version : nil
            status = availableVersion == nil ? "You're up to date (\(current))." : "Version \(version) is available."
        } catch { status = error.localizedDescription }
    }

    func download() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            let release = try await latestRelease()
            guard let zip = release.assets.first(where: { $0.name == "Mockingbird-macos.zip" }),
                  let checksum = release.assets.first(where: { $0.name == "Mockingbird-macos.zip.sha256" }) else {
                throw UpdateError.message("The latest GitHub release is missing its app archive or checksum.")
            }
            status = "Downloading \(release.tag_name)…"
            async let archiveResult = URLSession.shared.data(from: zip.browser_download_url)
            async let checksumResult = URLSession.shared.data(from: checksum.browser_download_url)
            let (archiveData, _) = try await archiveResult
            let (checksumData, _) = try await checksumResult
            let expected = String(decoding: checksumData, as: UTF8.self).split(whereSeparator: \.isWhitespace).first.map(String.init)?.lowercased()
            let actual = SHA256.hash(data: archiveData).map { String(format: "%02x", $0) }.joined()
            guard expected == actual else { throw UpdateError.message("SHA-256 verification failed; the update was not installed.") }

            let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("Mockingbird/Updates", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            let archive = root.appendingPathComponent("Mockingbird-macos.zip")
            try archiveData.write(to: archive, options: .atomic)
            let extracted = root.appendingPathComponent("Staged", isDirectory: true)
            try? FileManager.default.removeItem(at: extracted)
            try FileManager.default.createDirectory(at: extracted, withIntermediateDirectories: true)
            try run("/usr/bin/ditto", ["-x", "-k", archive.path, extracted.path])
            let app = extracted.appendingPathComponent("Mockingbird.app")
            let executable = app.appendingPathComponent("Contents/MacOS/Mockingbird")
            let plist = app.appendingPathComponent("Contents/Info.plist")
            guard FileManager.default.fileExists(atPath: executable.path),
                  let info = NSDictionary(contentsOf: plist) as? [String: Any],
                  info["CFBundleIdentifier"] as? String == "com.codekidrgb.Mockingbird" else {
                throw UpdateError.message("The downloaded archive is not a valid Mockingbird app.")
            }
            stagedAppURL = app
            availableVersion = release.tag_name
            status = "Downloaded and SHA-256 verified. Safe to keep recording; install after you stop and choose to restart."
        } catch { status = "Update failed: \(error.localizedDescription)" }
    }

    func install(isRecording: Bool) {
        guard !isRecording, let stagedAppURL else { return }
        do {
            let target = Bundle.main.bundleURL
            let helper = FileManager.default.temporaryDirectory.appendingPathComponent("mockingbird-update-\(UUID().uuidString).sh")
            let script = """
            #!/bin/bash
            set -e
            while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 1; done
            /usr/bin/ditto "\(stagedAppURL.path)" "\(target.path)"
            /usr/bin/open "\(target.path)"
            rm -f "$0"
            """
            try script.write(to: helper, atomically: true, encoding: .utf8)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = [helper.path]
            try process.run()
            NSApp.terminate(nil)
        } catch { status = "Could not launch installer: \(error.localizedDescription)" }
    }

    private func latestRelease() async throws -> Release {
        let url = URL(string: "https://api.github.com/repos/codekid-rgb/Mockingbird/releases/latest")!
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Mockingbird updater", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw UpdateError.message("No public GitHub release found. Publish a versioned release first.")
        }
        return try JSONDecoder().decode(Release.self, from: data)
    }

    private func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = candidate.split(separator: ".").map { Int($0) ?? 0 }
        let b = current.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private func run(_ path: String, _ args: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw UpdateError.message("Could not extract the update archive.") }
    }

    private enum UpdateError: LocalizedError {
        case message(String)
        var errorDescription: String? { if case .message(let value) = self { return value }; return nil }
    }
}

struct AppUpdateSettingsView: View {
    @EnvironmentObject private var recorder: RecordingManager
    @StateObject private var updater = AppUpdater()

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("App updates", systemImage: "arrow.down.circle").font(.headline)
            Text("Check and download updates from public GitHub releases in the background. Recording and live transcription continue uninterrupted. Installing requires a restart.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(updater.isBusy ? "Working…" : "Check for updates") {
                    Task { await updater.check() }
                }
                .disabled(updater.isBusy)
                Spacer()
                if updater.availableVersion != nil && updater.stagedAppURL == nil {
                    Button("Download update") { Task { await updater.download() } }
                        .disabled(updater.isBusy)
                }
                if updater.stagedAppURL != nil {
                    Button("Install & Relaunch") { updater.install(isRecording: recorder.isRecording) }
                        .buttonStyle(.borderedProminent)
                        .disabled(recorder.isRecording)
                }
            }
            Text(updater.status).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            if recorder.isRecording && updater.stagedAppURL != nil {
                Label("Update is staged. Stop recording before installing.", systemImage: "record.circle")
                    .font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.quaternary))
        .task { await updater.check() }
    }
}
