import AVFoundation
import Combine
import Foundation

@MainActor
final class AudioPlaybackManager: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var playbackRate: Float = 1.0
    @Published var errorMessage: String?

    private var player: AVAudioPlayer?
    private(set) var audioURL: URL?

    var currentTime: TimeInterval {
        player?.currentTime ?? 0
    }

    func toggle(url: URL) {
        if audioURL == url, let player {
            if player.isPlaying {
                player.pause()
                isPlaying = false
            } else if player.play() {
                isPlaying = true
                errorMessage = nil
            } else {
                errorMessage = "The audio file could not be played."
            }
            return
        }

        stop()
        do {
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.enableRate = true
            guard newPlayer.prepareToPlay() else {
                errorMessage = "The audio file could not be prepared for playback."
                return
            }
            newPlayer.rate = playbackRate
            guard newPlayer.play() else {
                errorMessage = "The audio file could not be prepared for playback."
                return
            }
            player = newPlayer
            audioURL = url
            duration = newPlayer.duration
            isPlaying = true
            errorMessage = nil
        } catch {
            errorMessage = "Could not play recording: \(error.localizedDescription)"
        }
    }

    func seek(to time: TimeInterval, in url: URL) {
        if audioURL != url {
            stop()
            do {
                let newPlayer = try AVAudioPlayer(contentsOf: url)
                newPlayer.delegate = self
                newPlayer.enableRate = true
                guard newPlayer.prepareToPlay() else {
                    errorMessage = "The audio file could not be prepared for playback."
                    return
                }
                newPlayer.rate = playbackRate
                player = newPlayer
                audioURL = url
                duration = newPlayer.duration
                errorMessage = nil
            } catch {
                errorMessage = "Could not open recording: \(error.localizedDescription)"
                return
            }
        }
        seek(to: time)
    }

    func play(from time: TimeInterval, in url: URL) {
        seek(to: time, in: url)
        guard let player else { return }
        if !player.isPlaying {
            guard player.play() else {
                errorMessage = "The audio file could not be played."
                return
            }
        }
        isPlaying = true
        errorMessage = nil
    }

    func setPlaybackRate(_ rate: Float) {
        let supportedRate = min(max(rate, 0.5), 2.0)
        playbackRate = supportedRate
        player?.rate = supportedRate
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        player.currentTime = min(max(0, time), player.duration)
    }

    func stop() {
        player?.stop()
        player = nil
        audioURL = nil
        duration = 0
        isPlaying = false
        errorMessage = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        isPlaying = false
        if flag {
            player.currentTime = 0
        }
    }
}
