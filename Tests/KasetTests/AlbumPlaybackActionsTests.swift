import Foundation
import Testing
@testable import Kaset

@Suite(.serialized, .tags(.viewModel), .timeLimit(.minutes(1)))
@MainActor
struct AlbumPlaybackActionsTests {
    var mockClient: MockYTMusicClient
    var playerService: PlayerService

    init() {
        self.mockClient = MockYTMusicClient()
        self.playerService = PlayerService()
    }

    @Test("Add album to queue last fetches and prepares album songs")
    func addAlbumToQueueLastFetchesAndPreparesAlbumSongs() async {
        let album = TestFixtures.makeAlbum(id: "MPRE-album", title: "Album Title", artistName: "Album, Album Artist")
        let track = Song(id: "track-1", title: "Track 1", artists: [], videoId: "track-1", isExplicit: true)
        let playlist = TestFixtures.makePlaylist(id: album.id, title: album.title)
        self.mockClient.playlistDetails[album.id] = PlaylistDetail(
            playlist: playlist,
            tracks: [track],
            duration: nil
        )

        AlbumPlaybackActions.addAlbumToQueueLast(
            album,
            client: self.mockClient,
            playerService: self.playerService
        )

        await self.awaitQueueCount(1)

        #expect(self.playerService.queue.first?.title == "Track 1")
        #expect(self.playerService.queue.first?.artists.map(\.name) == ["Album Artist"])
        #expect(self.playerService.queue.first?.album?.id == album.id)
        #expect(self.playerService.queue.first?.thumbnailURL == album.thumbnailURL)
        #expect(self.playerService.queue.first?.isExplicit == true)
    }

    @Test("Playing an album starts only the first playable track")
    func playAlbumStartsOnlyFirstTrack() async {
        let album = TestFixtures.makeAlbum(id: "MPREb_9OTLXftL4x5", title: "SMOKE IT OFF!", artistName: "Lumi Athena")
        let playlist = TestFixtures.makePlaylist(id: album.id, title: album.title)
        let tracks = [
            Song(id: "GwPqpdy5lKM", title: "SMOKE IT OFF!", artists: [], videoId: "GwPqpdy5lKM", playlistSetVideoId: "set-1"),
            Song(id: "uGPkmkFppcQ", title: "SMOKE IT OFF! MEGA MIX", artists: [], videoId: "uGPkmkFppcQ", playlistSetVideoId: "set-2"),
        ]
        self.mockClient.playlistDetails[album.id] = PlaylistDetail(playlist: playlist, tracks: tracks, duration: nil)

        await AlbumPlaybackActions.playAlbum(album, client: self.mockClient, playerService: self.playerService).value

        #expect(self.playerService.currentTrack?.videoId == "GwPqpdy5lKM")
        #expect(self.playerService.queue.map(\.videoId) == ["GwPqpdy5lKM", "uGPkmkFppcQ"])
        #expect(PlaylistNowPlaying.index(in: tracks, player: self.playerService) == 0)
        #expect(!PlaylistNowPlaying.isNowPlaying(trackAt: 1, in: tracks, player: self.playerService))
    }

    @Test("A delayed album cannot replace a newer direct queue")
    func delayedAlbumCannotReplaceNewerQueue() async {
        let album = TestFixtures.makeAlbum(id: "MPRE-delayed", title: "Delayed", artistName: "Artist")
        let playlist = TestFixtures.makePlaylist(id: album.id, title: album.title)
        self.mockClient.playlistDetails[album.id] = PlaylistDetail(
            playlist: playlist,
            tracks: [Song(id: "stale", title: "Stale", artists: [], videoId: "stale")],
            duration: nil
        )
        let requestStarted = AsyncGate()
        let releaseRequest = AsyncGate()
        self.mockClient.beforeGetPlaylistReturn = { _ in
            await requestStarted.open()
            await releaseRequest.wait()
        }

        let albumTask = AlbumPlaybackActions.playAlbum(
            album,
            client: self.mockClient,
            playerService: self.playerService
        )
        await requestStarted.wait()
        let replacement = Song(
            id: "replacement",
            title: "Replacement",
            artists: [],
            videoId: "replacement"
        )
        await self.playerService.playQueue([replacement], startingAt: 0)
        let replacementEntryIDs = self.playerService.queueEntries.map(\.id)

        await releaseRequest.open()
        await albumTask.value

        #expect(self.playerService.queue == [replacement])
        #expect(self.playerService.queueEntries.map(\.id) == replacementEntryIDs)
        #expect(self.playerService.currentTrack?.videoId == replacement.videoId)
    }

    @Test("A delayed album addition cannot target a replacement queue")
    func delayedAlbumAdditionCannotMutateReplacementQueue() async {
        let album = TestFixtures.makeAlbum(id: "MPRE-add-delayed", title: "Delayed", artistName: "Artist")
        let playlist = TestFixtures.makePlaylist(id: album.id, title: album.title)
        self.mockClient.playlistDetails[album.id] = PlaylistDetail(
            playlist: playlist,
            tracks: [Song(id: "stale", title: "Stale", artists: [], videoId: "stale")],
            duration: nil
        )
        let requestStarted = AsyncGate()
        let releaseRequest = AsyncGate()
        self.mockClient.beforeGetPlaylistReturn = { _ in
            await requestStarted.open()
            await releaseRequest.wait()
        }
        let original = Song(id: "original", title: "Original", artists: [], videoId: "original")
        await self.playerService.playQueue([original], startingAt: 0)

        let additionTask = AlbumPlaybackActions.addAlbumToQueueLast(
            album,
            client: self.mockClient,
            playerService: self.playerService
        )
        await requestStarted.wait()
        let replacement = Song(
            id: "replacement",
            title: "Replacement",
            artists: [],
            videoId: "replacement"
        )
        await self.playerService.playQueue([replacement], startingAt: 0)
        let replacementEntryIDs = self.playerService.queueEntries.map(\.id)

        await releaseRequest.open()
        await additionTask.value

        #expect(self.playerService.queue == [replacement])
        #expect(self.playerService.queueEntries.map(\.id) == replacementEntryIDs)
    }

    @Test("Pausing does not cancel a pending album addition")
    func pausePreservesPendingAlbumAddition() async {
        let album = TestFixtures.makeAlbum(id: "MPRE-add-pause", title: "Delayed", artistName: "Artist")
        let playlist = TestFixtures.makePlaylist(id: album.id, title: album.title)
        let albumSong = Song(id: "album-song", title: "Album Song", artists: [], videoId: "album-song")
        self.mockClient.playlistDetails[album.id] = PlaylistDetail(
            playlist: playlist,
            tracks: [albumSong],
            duration: nil
        )
        let requestStarted = AsyncGate()
        let releaseRequest = AsyncGate()
        self.mockClient.beforeGetPlaylistReturn = { _ in
            await requestStarted.open()
            await releaseRequest.wait()
        }
        let current = Song(id: "current", title: "Current", artists: [], videoId: "current")
        await self.playerService.playQueue([current], startingAt: 0)

        let additionTask = AlbumPlaybackActions.addAlbumToQueueLast(
            album,
            client: self.mockClient,
            playerService: self.playerService
        )
        await requestStarted.wait()
        await self.playerService.pause()
        await releaseRequest.open()
        await additionTask.value

        #expect(self.playerService.queue.map(\.videoId) == [current.videoId, albumSong.videoId])
    }

    private func awaitQueueCount(_ expectedCount: Int) async {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(1))

        while self.playerService.queue.count != expectedCount {
            guard clock.now < deadline else { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}
