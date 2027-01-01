import Foundation
import Testing
@testable import Kaset

@Suite(.serialized, .tags(.service))
@MainActor
struct PlaylistNowPlayingTests {
    @Test("Only the first album row is now playing when the first track starts")
    func firstAlbumTrackHighlightsOnlyItsOwnRow() async throws {
        let data = try TestFixtures.json("album_smoke_it_off")
        let detail = PlaylistParser.parsePlaylistWithContinuation(data, playlistId: "MPREb_9OTLXftL4x5").detail
        let harness = PlayerHarness()
        defer { harness.tearDown() }

        await harness.player.playQueue(detail.tracks, startingAt: 0)

        #expect(harness.player.currentTrack?.videoId == "GwPqpdy5lKM")
        #expect(PlaylistNowPlaying.index(in: detail.tracks, player: harness.player) == 0)
        #expect(PlaylistNowPlaying.isNowPlaying(trackAt: 0, in: detail.tracks, player: harness.player))
        #expect(!PlaylistNowPlaying.isNowPlaying(trackAt: 1, in: detail.tracks, player: harness.player))
        #expect(detail.tracks.indices.filter {
            PlaylistNowPlaying.isNowPlaying(trackAt: $0, in: detail.tracks, player: harness.player)
        } == [0])
    }

    @Test("Duplicate video IDs highlight only the playing queue occurrence")
    func duplicateVideoIDsHighlightPlayingOccurrence() async {
        let first = Song(
            id: "repeat", title: "Repeat", artists: [], videoId: "repeat", playlistSetVideoId: "set-1"
        )
        let second = Song(
            id: "repeat", title: "Repeat", artists: [], videoId: "repeat", playlistSetVideoId: "set-2"
        )
        let harness = PlayerHarness()
        defer { harness.tearDown() }

        await harness.player.playQueue([first, second], startingAt: 1)

        #expect(PlaylistNowPlaying.index(in: [first, second], player: harness.player) == 1)
        #expect(!PlaylistNowPlaying.isNowPlaying(trackAt: 0, in: [first, second], player: harness.player))
        #expect(PlaylistNowPlaying.isNowPlaying(trackAt: 1, in: [first, second], player: harness.player))
    }

    @Test("Duplicate video IDs without set IDs still highlight only the playing occurrence")
    func duplicateVideoIDsWithoutSetIDsHighlightPlayingOccurrence() async {
        let first = Song(id: "repeat", title: "Repeat", artists: [], videoId: "repeat")
        let second = Song(id: "repeat", title: "Repeat", artists: [], videoId: "repeat")
        let harness = PlayerHarness()
        defer { harness.tearDown() }

        await harness.player.playQueue([first, second], startingAt: 1)

        #expect(PlaylistNowPlaying.index(in: [first, second], player: harness.player) == 1)
        #expect(!PlaylistNowPlaying.isNowPlaying(trackAt: 0, in: [first, second], player: harness.player))
        #expect(PlaylistNowPlaying.isNowPlaying(trackAt: 1, in: [first, second], player: harness.player))
    }

    @Test("Filtered playlist playback highlights the matching source row")
    func filteredPlaybackHighlightsMatchingSourceRow() async {
        let first = Song(
            id: "repeat", title: "Repeat", artists: [], videoId: "repeat", playlistSetVideoId: "set-1"
        )
        let other = Song(id: "other", title: "Other", artists: [], videoId: "other", playlistSetVideoId: "set-other")
        let second = Song(
            id: "repeat", title: "Repeat", artists: [], videoId: "repeat", playlistSetVideoId: "set-2"
        )
        let displayed = [first, other, second]
        let harness = PlayerHarness()
        defer { harness.tearDown() }

        await harness.player.playQueue([second], startingAt: 0)

        #expect(PlaylistNowPlaying.index(in: displayed, player: harness.player) == 2)
        #expect(!PlaylistNowPlaying.isNowPlaying(trackAt: 0, in: displayed, player: harness.player))
        #expect(PlaylistNowPlaying.isNowPlaying(trackAt: 2, in: displayed, player: harness.player))
    }
}
