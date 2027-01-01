import Foundation

@MainActor
enum PlaylistNowPlaying {
    static func index(in tracks: [Song], player: PlayerService) -> Int? {
        guard let current = player.currentTrack else { return nil }
        if let index = self.playlistSetIndex(in: tracks, player: player, current: current) {
            return index
        }
        return self.videoIdIndex(in: tracks, player: player, current: current)
    }

    static func isNowPlaying(trackAt index: Int, in tracks: [Song], player: PlayerService) -> Bool {
        self.index(in: tracks, player: player) == index
    }

    private static func playlistSetIndex(in tracks: [Song], player: PlayerService, current: Song) -> Int? {
        guard let queued = self.playingSong(player),
              queued.videoId == current.videoId,
              let setVideoId = queued.playlistSetVideoId, !setVideoId.isEmpty
        else { return nil }
        return tracks.firstIndex { $0.playlistSetVideoId == setVideoId && $0.videoId == current.videoId }
    }

    private static func playingSong(_ player: PlayerService) -> Song? {
        if let id = player.queueEntryIDOwningCurrentPlayback {
            return player.playbackQueue.entry(id: id)?.song
        }
        return player.playbackQueue.current?.song
    }

    private static func videoIdIndex(in tracks: [Song], player: PlayerService, current: Song) -> Int? {
        let matches = tracks.indices.filter { tracks[$0].videoId == current.videoId }
        guard let first = matches.first else { return nil }
        guard matches.count > 1, tracks.map(\.videoId) == player.queue.map(\.videoId) else { return first }
        let queueIndex = player.activePlaybackQueueIndex ?? player.currentIndex
        let occurrence = player.queue.prefix(max(queueIndex, 0)).count { $0.videoId == current.videoId }
        return matches.indices.contains(occurrence) ? matches[occurrence] : first
    }
}
