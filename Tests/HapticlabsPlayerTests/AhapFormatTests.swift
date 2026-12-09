import Foundation
@testable import HapticlabsPlayer
import HapticsEngine
import XCTest

/// Decodes the .ahap files of the test resources, which the example app plays as well.
final class AhapFormatTests: XCTestCase {
    private var resources: URL {
        get throws {
            try XCTUnwrap(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        }
    }

    /// - Returns: What the file at `path` in the resources decodes to, with the files it plays
    ///   along with
    private func decoded(_ path: String) throws -> DecodedAhapContent {
        let resources = try resources
        let source = HapticSource(bytes: try Data(contentsOf: resources.appendingPathComponent(path)), path: path, resourcesDirectory: resources)
        return try decodedAhap(of: source)
    }

    /// - Returns: The paths of the .ahap files in the resources, relative to them: relative from
    ///   the start, as the bundle's path and the resolved paths of its files differ under /tmp
    private func ahapPaths() throws -> [String] {
        try FileManager.default.subpathsOfDirectory(atPath: try resources.path)
            .filter { $0.hasSuffix(".ahap") }
            .sorted()
    }

    func testEveryExampleFilePlaysAllItHolds() throws {
        let paths = try ahapPaths()
        XCTAssertEqual(paths.count, 7)

        for path in paths {
            let decoded = try decoded(path)
            XCTAssertEqual(decoded.warnings, [], path)
            XCTAssertFalse(decoded.content.patterns.isEmpty, path)
            for clip in decoded.content.media {
                let mediaFile = try resources.appendingPathComponent(path).deletingLastPathComponent().appendingPathComponent(clip.link)
                XCTAssertTrue(FileManager.default.fileExists(atPath: mediaFile.path), "\(clip.link) of \(path)")
            }
        }
    }

    func testAStudioExportPlaysWithTheFileItListsAndItsAudio() throws {
        let content = try decoded("studio-export/track.ahap").content

        // The steady vibration and two transients of the track's file, and the swell of the file
        // it lists, in a pattern of its own with its curves
        XCTAssertEqual(content.patterns.count, 2)
        XCTAssertEqual(content.patterns[0].events.map(\.kind), [.continuous, .transient, .transient])
        XCTAssertEqual(content.patterns[1].events.map(\.kind), [.continuous])
        XCTAssertEqual(content.patterns[1].parameterCurves.map(\.parameter), [.hapticIntensity, .hapticSharpness])
        XCTAssertEqual(content.media, [MediaClip(link: "chime.wav", start: 0, duration: 0.6, volume: 1)])
        XCTAssertEqual(content.hapticsDuration, 2)
    }

    func testAnExportWithAudioPlaysItFromTheStart() throws {
        let content = try decoded("Button.ahap").content

        XCTAssertEqual(content.media, [MediaClip(link: "4bab56049a1248eeac8397f6c3f850e9short.wav", start: 0, duration: nil, volume: 1)])
        XCTAssertEqual(content.patterns.count, 1)
    }

    func testTransientsWithTheirOwnCurvesStayInOnePattern() throws {
        let content = try decoded("CatPurring.ahap").content

        XCTAssertEqual(content.patterns.count, 1)
        XCTAssertTrue(content.patterns[0].events.allSatisfy { $0.kind == .transient })
        XCTAssertEqual(content.patterns[0].parameterCurves.count, content.patterns[0].events.count)
    }

    func testAudioEventsPlayAtTheirTimesAndVolumes() throws {
        let content = try decoded("audio-events.ahap").content

        XCTAssertEqual(content.media, [
            MediaClip(link: "chime.wav", start: 0, duration: nil, volume: 1),
            MediaClip(link: "chime.wav", start: 0.4, duration: nil, volume: 0.5),
            MediaClip(link: "chime.wav", start: 1.2, duration: 0.15, volume: 1),
        ])
        XCTAssertEqual(content.patterns.flatMap(\.events).count, 3)
    }

    func testEnvelopesKeepTheirCurvesAndParameters() throws {
        let pattern = try XCTUnwrap(decoded("envelopes.ahap").content.patterns.first)

        XCTAssertEqual(pattern.events.count, 4)
        XCTAssertEqual(pattern.events[0].attackTime, 0.9)
        XCTAssertEqual(pattern.events[0].releaseTime, 0.75)
        XCTAssertEqual(pattern.events[2].isSustained, false)
        XCTAssertEqual(pattern.events[2].decayTime, 0.95)
        XCTAssertEqual(pattern.parameterCurves.map(\.parameter), [.hapticSharpness])
        XCTAssertEqual(pattern.dynamicParameters, [DynamicParameter(parameter: .hapticIntensity, time: 4.5, value: 0.5)])
    }

    func testLeavesOutPatternsWithoutEvents() {
        let silent = DecodedAhap(pattern: HapticPattern(events: [], parameterCurves: [ParameterCurve(parameter: .hapticIntensity, time: 0, controlPoints: [ControlPoint(time: 0, value: 1)])]), media: [MediaClip(link: "a.wav")], supportingFiles: [], warnings: ["a"])
        let playing = DecodedAhap(pattern: HapticPattern(events: [HapticEvent(kind: .transient, time: 1)]), media: [], supportingFiles: [], warnings: ["a", "b"])

        let content = decodedAhapContent(of: [silent, playing])

        XCTAssertEqual(content.content.patterns, [playing.pattern])
        XCTAssertEqual(content.content.media, silent.media)
        XCTAssertEqual(content.warnings, ["a", "b"])
    }

    func testFailsForFilesWhoseListedFilesAreMissing() throws {
        let resources = try resources
        let json = """
            {"Metadata": {"Description": "AHAP_FILES=[missing.ahap]"}, "Pattern": []}
            """
        let source = HapticSource(bytes: Data(json.utf8), path: "studio-export/track.ahap", resourcesDirectory: resources)

        XCTAssertThrowsError(try decodedAhap(of: source))
    }

    func testTheFormatDecodesWhatTheFilesPlay() throws {
        let resources = try resources
        let path = "heartbeat.ahap"
        let source = HapticSource(bytes: try Data(contentsOf: resources.appendingPathComponent(path)), path: path, resourcesDirectory: resources)

        let content = try AhapFormat().decode(source)

        XCTAssertEqual(AhapFormat().name, ".ahap")
        XCTAssertEqual(content.patterns.flatMap(\.events).count, 6)
        XCTAssertEqual(content.media, [])
    }
}
