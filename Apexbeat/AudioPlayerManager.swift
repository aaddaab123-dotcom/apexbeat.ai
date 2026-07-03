//
//  AudioPlayerManager.swift
//  Apexbeat
//

import Foundation
import AVFoundation
import MediaPlayer

// MARK: - API Response Models

struct TopicAudioFile: Decodable {
    let language: String
    let s3Url: String
    let fileName: String
}

struct TopicAudio: Decodable {
    let id: String
    let title: String
    let category: String
    let audioFiles: [TopicAudioFile]

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, category, audioFiles
    }
}

private struct TopicAudioResponse: Decodable {
    let topic: TopicAudio
}

private struct PresignedURLResponse: Decodable {
    let url: String
}

// MARK: - Audio Player Manager

@Observable
@MainActor
class AudioPlayerManager {
    var topicAudio: TopicAudio?
    var availableLanguages: [String] = []
    var selectedLanguage: String = "english"
    var isLoadingAudio = false
    var isLoadingPresigned = false
    var isPlaying = false
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0
    var errorMessage: String?
    var playbackSpeed: Double = 1.0

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    var hasAudio: Bool { topicAudio != nil && !availableLanguages.isEmpty }
    var hasPlayer: Bool { player != nil }

    func fetchAudioFiles(for topicId: String) async {
        isLoadingAudio = true
        errorMessage = nil
        defer { isLoadingAudio = false }

        do {
            let response: TopicAudioResponse = try await APIClient.request(
                "GET", path: "/api/topics/audios/by-topic/\(topicId)", authenticated: true
            )
            topicAudio = response.topic
            availableLanguages = response.topic.audioFiles.map(\.language)
            if let first = availableLanguages.first {
                selectedLanguage = first
            }
        } catch {
            #if DEBUG
            print("[AudioPlayerManager] fetchAudioFiles error: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    func loadAndPlay() async {
        guard let audio = topicAudio else { return }

        isLoadingPresigned = true
        errorMessage = nil
        defer { isLoadingPresigned = false }

        do {
            let response: PresignedURLResponse = try await APIClient.request(
                "GET",
                path: "/api/s3/topics/\(audio.id)/presigned?lang=\(selectedLanguage)",
                authenticated: true
            )

            guard let url = URL(string: response.url) else {
                errorMessage = "Invalid audio URL"
                return
            }

            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try? AVAudioSession.sharedInstance().setActive(true)

            stopPlayback()

            let playerItem = AVPlayerItem(url: url)
            player = AVPlayer(playerItem: playerItem)

            let dur = try await playerItem.asset.load(.duration)
            if dur.isValid && !dur.isIndefinite {
                duration = CMTimeGetSeconds(dur)
            }

            let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
            timeObserver = player?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
                Task { @MainActor in
                    guard let self else { return }
                    self.currentTime = CMTimeGetSeconds(time)
                    self.updateNowPlayingElapsedTime()
                }
            }

            endObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: playerItem,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.isPlaying = false
                    self?.currentTime = 0
                    self?.updateNowPlayingPlaybackState()
                }
            }

            setupRemoteCommands()
            updateNowPlayingInfo()

            player?.rate = Float(playbackSpeed)
            isPlaying = true
            updateNowPlayingPlaybackState()
        } catch {
            #if DEBUG
            print("[AudioPlayerManager] loadAndPlay error: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    func togglePlayback() async {
        if player != nil {
            if isPlaying {
                player?.pause()
                isPlaying = false
            } else {
                player?.play()
                player?.rate = Float(playbackSpeed)
                isPlaying = true
            }
            updateNowPlayingPlaybackState()
        } else {
            await loadAndPlay()
        }
    }

    func seek(to time: TimeInterval) {
        let cmTime = CMTime(seconds: time, preferredTimescale: 600)
        player?.seek(to: cmTime)
        currentTime = time
        updateNowPlayingElapsedTime()
    }

    func skipForward(_ seconds: TimeInterval) {
        seek(to: min(duration, currentTime + seconds))
    }

    func skipBackward(_ seconds: TimeInterval) {
        seek(to: max(0, currentTime - seconds))
    }

    func setPlaybackSpeed(_ speed: Double) {
        playbackSpeed = speed
        if isPlaying {
            player?.rate = Float(speed)
        }
        updateNowPlayingPlaybackState()
    }

    func switchLanguage(to language: String) async {
        selectedLanguage = language
        let wasPlaying = isPlaying
        stopPlayback()
        if wasPlaying {
            await loadAndPlay()
        }
    }

    func stopPlayback() {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
            timeObserver = nil
        }
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
            endObserver = nil
        }
        player?.pause()
        player = nil
        isPlaying = false
        currentTime = 0
        clearNowPlaying()
    }

    // MARK: - Now Playing Info

    private func updateNowPlayingInfo() {
        var info = [String: Any]()
        info[MPMediaItemPropertyTitle] = topicAudio?.title ?? "Apexbeat Podcast"
        info[MPMediaItemPropertyArtist] = topicAudio?.category ?? "Apexbeat"
        info[MPMediaItemPropertyPlaybackDuration] = duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? playbackSpeed : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func updateNowPlayingElapsedTime() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
    }

    private func updateNowPlayingPlaybackState() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? playbackSpeed : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
    }

    private func clearNowPlaying() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    // MARK: - Remote Command Center

    private func setupRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()

        commandCenter.playCommand.isEnabled = true
        commandCenter.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPlaying else { return }
                await self.togglePlayback()
            }
            return .success
        }

        commandCenter.pauseCommand.isEnabled = true
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                await self.togglePlayback()
            }
            return .success
        }

        commandCenter.togglePlayPauseCommand.isEnabled = true
        commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                await self?.togglePlayback()
            }
            return .success
        }

        commandCenter.skipForwardCommand.isEnabled = true
        commandCenter.skipForwardCommand.preferredIntervals = [30]
        commandCenter.skipForwardCommand.addTarget { [weak self] event in
            Task { @MainActor in
                let interval = (event as? MPSkipIntervalCommandEvent)?.interval ?? 30
                self?.skipForward(interval)
            }
            return .success
        }

        commandCenter.skipBackwardCommand.isEnabled = true
        commandCenter.skipBackwardCommand.preferredIntervals = [15]
        commandCenter.skipBackwardCommand.addTarget { [weak self] event in
            Task { @MainActor in
                let interval = (event as? MPSkipIntervalCommandEvent)?.interval ?? 15
                self?.skipBackward(interval)
            }
            return .success
        }

        commandCenter.changePlaybackPositionCommand.isEnabled = true
        commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in
                self?.seek(to: posEvent.positionTime)
            }
            return .success
        }
    }
}
