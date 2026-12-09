#if canImport(AVFoundation) && canImport(CoreHaptics)
import Foundation
import HapticlabsPlayer
import HapticsEngine
import XCTest

@MainActor
final class HapticlabsPlayerTests: XCTestCase {
    /// - Returns: The absolute path of an .ahap file in the test resources
    private func resourcePath(_ name: String) throws -> String {
        try XCTUnwrap(Bundle.module.url(forResource: "Fixtures", withExtension: nil)).appendingPathComponent(name).path
    }

    private func metadata(of path: String) async -> HapticMetadata? {
        await withCheckedContinuation { continuation in
            HapticlabsPlayer.shared.getMetadata(path: path) { continuation.resume(returning: $0) }
        }
    }

    func testPlaysAnExportWithItsAudio() async throws {
        let completed = expectation(description: "Playback completes")

        _ = HapticlabsPlayer.shared.play(path: try resourcePath("Button.ahap")) { completed.fulfill() }

        await fulfillment(of: [completed], timeout: 10)
    }

    func testPlaysAnExportWithTheFileItLists() async throws {
        let completed = expectation(description: "Playback completes")
        let started = expectation(description: "Playback starts")

        _ = HapticlabsPlayer.shared.play(path: try resourcePath("studio-export/track.ahap"), seek: 1.5, onStart: { _ in started.fulfill() }) {
            completed.fulfill()
        }

        await fulfillment(of: [started, completed], timeout: 10)
    }

    func testReadsWhatAnExportPlays() async throws {
        let buttonMetadata = await metadata(of: try resourcePath("Button.ahap"))
        let metadata = try XCTUnwrap(buttonMetadata)

        XCTAssertEqual(metadata.mediaPaths, [try resourcePath("4bab56049a1248eeac8397f6c3f850e9short.wav")])
        XCTAssertTrue(metadata.referencesAudio)
        XCTAssertFalse(metadata.referencesVideo)
        // The audio lasts 0.69 s, a little longer than the haptics
        XCTAssertTrue((0.69...0.8).contains(metadata.duration), "Duration \(metadata.duration)")
    }

    func testReadsNoMetadataOfFilesThatAreNoPatterns() async throws {
        let wavMetadata = await metadata(of: try resourcePath("chime.wav"))
        let missingMetadata = await metadata(of: try resourcePath("missing.ahap"))
        XCTAssertNil(wavMetadata)
        XCTAssertNil(missingMetadata)
    }

    func testPlayersShareTheFilesTheyPreload() async throws {
        let path = try resourcePath("heartbeat.ahap")
        let loaded = expectation(description: "Preload completes")
        HapticlabsPlayer.shared.preload(path: path) { loaded.fulfill() }
        await fulfillment(of: [loaded], timeout: 10)
        defer { HapticlabsPlayer.shared.unload(path: path) }

        var isLoaded = false
        HapticlabsPlayer().preload(path: path) { isLoaded = true }

        XCTAssertTrue(isLoaded)
    }

    @available(*, deprecated)
    func testTheOldApiPlaysFilesWithOrWithoutTheirExtension() async throws {
        let completed = expectation(description: "Both playbacks complete")
        completed.expectedFulfillmentCount = 2
        let player = HapticlabsPlayer()

        player.playAHAP(ahapPath: try resourcePath("heartbeat.ahap"), onCompletion: { completed.fulfill() })
        player.playAHAP(ahapPath: try resourcePath("heartbeat"), onCompletion: { completed.fulfill() })

        await fulfillment(of: [completed], timeout: 10)
    }

    @available(*, deprecated)
    func testTheOldApiMutes() {
        let player = HapticlabsPlayer()
        defer {
            player.setHapticsMute(mute: false)
            player.setAudioMute(mute: false)
        }

        player.setAudioMute(mute: true)

        XCTAssertTrue(player.isAudioMuted())
        XCTAssertTrue(HapticlabsPlayer.shared.isAudioMuted)
        XCTAssertEqual(player.isHapticsMuted(), false)
        player.setHapticsMute(mute: true)
        XCTAssertEqual(player.isHapticsMuted(), player.supportsHaptics)
    }
}
#endif
