import Foundation
import AVFoundation
import MediaPlayer
import UIKit
import Combine

enum RepeatMode: Int {
    case off = 0
    case all = 1
    case one = 2
}

/// 播放器：AVPlayer 封装 + 队列 / 随机 / 循环 / 锁屏信息 / 后台播放
final class PlayerEngine: NSObject, ObservableObject {
    @Published var current: Song?
    @Published var queue: [Song] = []
    @Published var isPlaying: Bool = false {
        didSet { refreshNowPlayingRate() }
    }
    @Published var isLoading: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var repeatMode: RepeatMode = .all
    @Published var shuffle: Bool = false
    @Published var errorMessage: String?

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var timeControlObs: NSKeyValueObservation?
    private var itemStatusObs: NSKeyValueObservation?
    private var endObserver: NSObjectProtocol?
    private var loadTask: Task<Void, Never>?

    override init() {
        super.init()
        setupSession()
        setupRemoteCommands()

        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] time in
            guard let self = self else { return }
            let s = time.seconds
            if s.isFinite {
                self.currentTime = s
            }
            if let d = self.player.currentItem?.duration.seconds, d.isFinite, d > 0 {
                self.duration = d
            }
        }

        timeControlObs = player.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let playing = (p.timeControlStatus == .playing)
                if self.isPlaying != playing {
                    self.isPlaying = playing
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            guard let self = self else { return }
            if let item = note.object as? AVPlayerItem, item == self.player.currentItem {
                self.handleItemEnd()
            }
        }
    }

    deinit {
        if let o = timeObserver { player.removeTimeObserver(o) }
        if let e = endObserver { NotificationCenter.default.removeObserver(e) }
        timeControlObs?.invalidate()
        itemStatusObs?.invalidate()
        loadTask?.cancel()
    }

    // MARK: - 对外操作

    /// 播放一首歌（list 会在传进来的列表里连续播放，锁歌自动跳过）
    func play(_ song: Song, in list: [Song]? = nil) {
        guard !song.locked else {
            errorMessage = "这首歌需要 VIP 或付费专辑，未登录账号无法播放"
            return
        }
        let playable = (list ?? [song]).filter { !$0.locked }
        queue = playable.isEmpty ? [song] : playable
        loadAndPlay(song)
    }

    func togglePlay() {
        guard current != nil else { return }
        if player.timeControlStatus == .playing {
            player.pause()
        } else {
            player.play()
        }
    }

    func pause() {
        player.pause()
    }

    func next() {
        guard !queue.isEmpty, let cur = current else { return }
        if shuffle {
            if queue.count <= 1 {
                loadAndPlay(queue[0])
                return
            }
            let idx = queue.firstIndex(where: { $0.id == cur.id }) ?? 0
            var pick = Int.random(in: 0..<queue.count)
            while pick == idx {
                pick = Int.random(in: 0..<queue.count)
            }
            loadAndPlay(queue[pick])
            return
        }
        let idx = queue.firstIndex(where: { $0.id == cur.id }) ?? -1
        if idx >= 0, idx + 1 < queue.count {
            loadAndPlay(queue[idx + 1])
        } else if repeatMode != .off, let first = queue.first {
            loadAndPlay(first)
        } else {
            player.pause()
            player.seek(to: .zero)
            currentTime = 0
        }
    }

    func previous() {
        guard !queue.isEmpty, let cur = current else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        let idx = queue.firstIndex(where: { $0.id == cur.id }) ?? -1
        if idx > 0 {
            loadAndPlay(queue[idx - 1])
        } else if repeatMode != .off, let last = queue.last {
            loadAndPlay(last)
        } else {
            seek(to: 0)
        }
    }

    func seek(to seconds: Double) {
        let maxDur = duration > 0 ? duration : seconds
        let clamped = max(0, min(seconds, maxDur))
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
        refreshNowPlayingRate()
    }

    func toggleShuffle() {
        shuffle.toggle()
    }

    func cycleRepeat() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    // MARK: - 内部

    private func handleItemEnd() {
        if repeatMode == .one, current != nil {
            player.seek(to: .zero)
            player.play()
            currentTime = 0
            return
        }
        next()
    }

    private func loadAndPlay(_ song: Song) {
        loadTask?.cancel()
        current = song
        currentTime = 0
        duration = song.duration
        isLoading = true
        errorMessage = nil

        let headers = MusicAPI.requestHeaders(for: song)
        loadTask = Task { [weak self] in
            do {
                let url = try await MusicAPI.playURL(for: song)
                if Task.isCancelled { return }
                await MainActor.run {
                    guard let self = self, self.current?.id == song.id else { return }
                    self.startPlayback(song: song, url: url, headers: headers)
                }
            } catch {
                if Task.isCancelled { return }
                await MainActor.run {
                    guard let self = self, self.current?.id == song.id else { return }
                    self.isLoading = false
                    self.errorMessage = "获取播放地址失败：\((error as? LocalizedError)?.errorDescription ?? "请稍后再试")"
                }
            }
        }
    }

    private func startPlayback(song: Song, url: URL, headers: [String: String]) {
        let asset: AVURLAsset
        if headers.isEmpty {
            asset = AVURLAsset(url: url)
        } else {
            asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        }
        let item = AVPlayerItem(asset: asset)
        itemStatusObs?.invalidate()
        itemStatusObs = item.observe(\.status, options: [.new]) { [weak self] it, _ in
            DispatchQueue.main.async {
                guard let self = self, self.current?.id == song.id else { return }
                if it.status == .failed {
                    self.isLoading = false
                    self.errorMessage = "这首歌暂时播放不了，换一首试试"
                } else if it.status == .readyToPlay {
                    self.isLoading = false
                    let d = self.player.currentItem?.duration.seconds ?? 0
                    if d.isFinite, d > 0 {
                        self.duration = d
                    }
                }
            }
        }
        player.replaceCurrentItem(with: item)
        player.play()
        updateNowPlaying()
    }

    // MARK: - 音频会话 / 锁屏

    private func setupSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.player.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.player.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.togglePlay() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let e = event as? MPChangePlaybackPositionCommandEvent {
                DispatchQueue.main.async { self?.seek(to: e.positionTime) }
            }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard let song = current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        let info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyAlbumTitle: song.album,
            MPMediaItemPropertyPlaybackDuration: duration > 0 ? duration : song.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        guard let cover = song.coverURL, let url = URL(string: cover) else { return }
        let songID = song.id
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let img = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                guard let self = self, self.current?.id == songID else { return }
                var cur = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                cur[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
                MPNowPlayingInfoCenter.default().nowPlayingInfo = cur
            }
        }.resume()
    }

    private func refreshNowPlayingRate() {
        guard current != nil else { return }
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
