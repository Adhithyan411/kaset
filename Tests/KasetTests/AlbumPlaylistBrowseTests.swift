import Foundation
import Testing
@testable import Kaset

@Suite(.tags(.parser))
struct AlbumPlaylistBrowseTests {
    private static let albumPlaylistID = "OLAK5uy_lqcFZTOPHGwcnP0nYMzNuY0IES0fl7Fe4"
    private static let albumBrowseID = "MPREb_tQfaWH32ovE"

    @Test("Playlist browse IDs prefix PL and OLAK IDs with VL and keep the rest as-is")
    func playlistBrowseIDs() {
        #expect(YTMusicClient.playlistBrowseId(for: Self.albumPlaylistID) == "VL\(Self.albumPlaylistID)")
        #expect(YTMusicClient.playlistBrowseId(for: "PLTEST") == "VLPLTEST")
        #expect(YTMusicClient.playlistBrowseId(for: "VLPLTEST") == "VLPLTEST")
        #expect(YTMusicClient.playlistBrowseId(for: Self.albumBrowseID) == Self.albumBrowseID)
        #expect(YTMusicClient.playlistBrowseId(for: "RDCLAKTEST") == "RDCLAKTEST")
        #expect(YTMusicClient.playlistBrowseId(for: Playlist.uploadedSongsBrowseID) == Playlist.uploadedSongsBrowseID)
    }

    @Test("An album's VL playlist page parses its tracks and keeps the OLAK library target")
    func parseHeaderlessAlbumPlaylist() throws {
        let data = try TestFixtures.json("album_playlist_without_header")

        let detail = PlaylistParser.parsePlaylistWithContinuation(data, playlistId: Self.albumPlaylistID).detail

        #expect(detail.isAlbum)
        #expect(detail.libraryTargetId == Self.albumPlaylistID)
        #expect(detail.title == "Unknown Playlist")
        #expect(detail.tracks.map(\.videoId) == ["wqaKHHxQFZc", "cNavPZ8GA6I", "3HuXFfq79I8"])
        #expect(detail.tracks.first?.title == "Come Together (2019 Mix)")
        #expect(detail.tracks.first?.artistsDisplay == "The Beatles")
        #expect(detail.tracks.allSatisfy { $0.album?.id == Self.albumBrowseID })
    }

    @Test("The SMOKE IT OFF! album keeps a distinct video ID on every track")
    func smokeItOffAlbumTrackIDsAreUnique() throws {
        let detail = PlaylistParser.parsePlaylistWithContinuation(
            try TestFixtures.json("album_smoke_it_off"),
            playlistId: "MPREb_9OTLXftL4x5"
        ).detail

        #expect(detail.title == "SMOKE IT OFF!")
        #expect(detail.tracks.map(\.videoId) == [
            "GwPqpdy5lKM", "uGPkmkFppcQ", "vbts4LfLcW0", "BHgmWp_5wIY",
            "YNkcEWFLIyU", "c2oDWityJUA", "VxvMugRTOWU", "A_xAdgR00RE",
        ])
        #expect(Set(detail.tracks.map(\.videoId)).count == detail.tracks.count)
        #expect(detail.tracks.map(\.title) == [
            "SMOKE IT OFF!", "SMOKE IT OFF! MEGA MIX", "SMOKE IT OFF!", "SMOKE IT OFF! INSTRUMENTAL",
            "SMOKE IT OFF! SPED UP", "SMOKE IT OFF! SLOWED", "SMOKE IT OFF! SPED UP", "SMOKE IT OFF! SLOWED",
        ])
    }
}
