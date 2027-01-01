import Foundation

@MainActor
enum PlaylistNowPlaying {
    static func index(in tracks: [Song], player: PlayerService) -> Int? {
        guard let current = player.currentTrack else { return nil }
        if let index = Self.playlistSetIndex(in: tracks, player: player, current: current) {
            return index
        }
        let matches = tracks.indices.filter { tracks[$0].videoId == current.videoId }
        guard let first = matches.first else { return nil }
        let queueIndex = player.activePlaybackQueueIndex ?? player.currentIndex
        let occurrence = player.queue.prefix(max(queueIndex, 0)).count { $0.videoId == current.videoId }
        return matches.indices.contains(occurrence) ? matches[occurrence] : first
    }

    static func isNowPlaying(trackAt index: Int, in tracks: [Song], player: PlayerService) -> Bool {
        self.index(in: tracks, player: player) == index
    }

    private static func playlistSetIndex(in tracks: [Song], player: PlayerService, current: Song) -> Int? {
        guard let queued = player.playbackQueue.current?.song,
              queued.videoId == current.videoId,
              let setVideoId = queued.playlistSetVideoId, !setVideoId.isEmpty
        else { return nil }
        return tracks.firstIndex { $0.playlistSetVideoId == setVideoId }
    }
}
