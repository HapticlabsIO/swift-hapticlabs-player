import Foundation
@testable import HapticlabsPlayer
import HapticsEngine
import XCTest

final class AhapParserTests: XCTestCase {
    private func parse(_ json: String) throws -> DecodedAhap {
        try parseAhap(Data(json.utf8))
    }

    func testReadsHapticEventsWithTheirParameters() throws {
        let decoded = try parse(
            """
            {"Version": 1.0, "Pattern": [
              {"Event": {"Time": 0.5, "EventType": "HapticTransient", "EventParameters": [
                {"ParameterID": "HapticIntensity", "ParameterValue": 0.8},
                {"ParameterID": "HapticSharpness", "ParameterValue": 0.2}]}},
              {"Event": {"Time": 1, "EventType": "HapticContinuous", "EventDuration": 2, "EventParameters": [
                {"ParameterID": "HapticIntensity", "ParameterValue": 0.6},
                {"ParameterID": "HapticSharpness", "ParameterValue": 0.7},
                {"ParameterID": "AttackTime", "ParameterValue": 0.1},
                {"ParameterID": "DecayTime", "ParameterValue": 0.2},
                {"ParameterID": "ReleaseTime", "ParameterValue": 0.3},
                {"ParameterID": "Sustained", "ParameterValue": 0}]}}
            ]}
            """
        )

        XCTAssertEqual(decoded.pattern.events, [
            HapticEvent(kind: .transient, time: 0.5, intensity: 0.8, sharpness: 0.2),
            HapticEvent(kind: .continuous, time: 1, duration: 2, intensity: 0.6, sharpness: 0.7, attackTime: 0.1, decayTime: 0.2, releaseTime: 0.3, isSustained: false),
        ])
        XCTAssertEqual(decoded.warnings, [])
    }

    func testEventsWithoutParametersPlayCoreHapticsDefaults() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Event": {"EventType": "HapticTransient"}},
              {"Event": {"EventType": "HapticContinuous", "EventDuration": 1}}
            ]}
            """
        )

        XCTAssertEqual(decoded.pattern.events, [
            HapticEvent(kind: .transient, time: 0, intensity: 1, sharpness: 0.5),
            HapticEvent(kind: .continuous, time: 0, duration: 1, intensity: 1, sharpness: 0.5, attackTime: 0, decayTime: 0, releaseTime: 0, isSustained: true),
        ])
    }

    func testClampsValuesToTheirRanges() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Event": {"Time": -1, "EventType": "HapticContinuous", "EventDuration": 45, "EventParameters": [
                {"ParameterID": "HapticIntensity", "ParameterValue": 1.5},
                {"ParameterID": "HapticSharpness", "ParameterValue": -0.5}]}},
              {"Parameter": {"ParameterID": "HapticSharpnessControl", "Time": 0, "ParameterValue": -3}}
            ]}
            """
        )

        // Continuous events last 30 s at most
        XCTAssertEqual(decoded.pattern.events, [HapticEvent(kind: .continuous, time: 0, duration: 30, intensity: 1, sharpness: 0)])
        XCTAssertEqual(decoded.pattern.dynamicParameters, [DynamicParameter(parameter: .hapticSharpness, time: 0, value: -1)])
    }

    func testTransientsHaveNoDuration() throws {
        let decoded = try parse(#"{"Pattern": [{"Event": {"EventType": "HapticTransient", "EventDuration": 2}}]}"#)

        XCTAssertEqual(decoded.pattern.events.map(\.duration), [0])
    }

    func testReadsAudioEventsAsMedia() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Event": {"Time": 0.25, "EventType": "AudioCustom", "EventWaveformPath": "clip.wav", "EventDuration": 1.5,
                "EventParameters": [{"ParameterID": "AudioVolume", "ParameterValue": 0.4}]}},
              {"Event": {"Time": 2, "EventType": "AudioCustom", "EventWaveformPath": "other.mp3"}}
            ]}
            """
        )

        XCTAssertEqual(decoded.media, [
            MediaClip(link: "clip.wav", start: 0.25, duration: 1.5, volume: 0.4),
            MediaClip(link: "other.mp3", start: 2, duration: nil, volume: 1),
        ])
        XCTAssertEqual(decoded.pattern.events, [])
    }

    func testTheVolumeControlMultipliesTheVolumeOfAudioEventsThatStartAfterIt() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Event": {"Time": 0, "EventType": "AudioCustom", "EventWaveformPath": "a.wav"}},
              {"Parameter": {"ParameterID": "AudioVolumeControl", "Time": 1, "ParameterValue": 0.5}},
              {"Event": {"Time": 1, "EventType": "AudioCustom", "EventWaveformPath": "b.wav",
                "EventParameters": [{"ParameterID": "AudioVolume", "ParameterValue": 0.5}]}},
              {"ParameterCurve": {"ParameterID": "AudioVolumeControl", "Time": 2, "ParameterCurveControlPoints": [
                {"Time": 0, "ParameterValue": 0}, {"Time": 1, "ParameterValue": 1}]}},
              {"Event": {"Time": 2.5, "EventType": "AudioCustom", "EventWaveformPath": "c.wav"}},
              {"Event": {"Time": 4, "EventType": "AudioCustom", "EventWaveformPath": "d.wav"}}
            ]}
            """
        )

        XCTAssertEqual(decoded.media.map(\.volume), [1, 0.25, 0.5, 1])
        // The volume control is no haptic control
        XCTAssertEqual(decoded.pattern.dynamicParameters, [])
        XCTAssertEqual(decoded.pattern.parameterCurves, [])
        XCTAssertEqual(decoded.warnings, [])
    }

    func testReadsDynamicParametersAndCurvesWithTheirPointsSinceTheirStart() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Parameter": {"ParameterID": "HapticIntensityControl", "Time": 1, "ParameterValue": 0.5}},
              {"ParameterCurve": {"ParameterID": "HapticSharpnessControl", "Time": 2, "ParameterCurveControlPoints": [
                {"Time": 0.5, "ParameterValue": 0.3}, {"Time": 0, "ParameterValue": 0.1}, {"Time": 0.5, "ParameterValue": -0.2}]}}
            ]}
            """
        )

        XCTAssertEqual(decoded.pattern.dynamicParameters, [DynamicParameter(parameter: .hapticIntensity, time: 1, value: 0.5)])
        // In order of their times, keeping the order of points at the same time
        XCTAssertEqual(decoded.pattern.parameterCurves, [
            ParameterCurve(parameter: .hapticSharpness, time: 2, controlPoints: [
                ControlPoint(time: 0, value: 0.1), ControlPoint(time: 0.5, value: 0.3), ControlPoint(time: 0.5, value: -0.2),
            ]),
        ])
    }

    func testReadsEveryHapticControl() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Parameter": {"ParameterID": "HapticIntensityControl", "ParameterValue": 0.5}},
              {"Parameter": {"ParameterID": "HapticSharpnessControl", "ParameterValue": 0.5}},
              {"Parameter": {"ParameterID": "HapticAttackTimeControl", "ParameterValue": 0.5}},
              {"Parameter": {"ParameterID": "HapticDecayTimeControl", "ParameterValue": 0.5}},
              {"Parameter": {"ParameterID": "HapticReleaseTimeControl", "ParameterValue": 0.5}}
            ]}
            """
        )

        XCTAssertEqual(decoded.pattern.dynamicParameters.map(\.parameter), ControlParameter.allCases)
        XCTAssertEqual(decoded.pattern.dynamicParameters.map(\.time), [0, 0, 0, 0, 0])
    }

    func testLeavesOutCurvesWithoutPointsAndParametersWithoutValues() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"ParameterCurve": {"ParameterID": "HapticIntensityControl", "Time": 1, "ParameterCurveControlPoints": []}},
              {"ParameterCurve": {"ParameterID": "HapticIntensityControl", "Time": 1, "ParameterCurveControlPoints": [{"Time": 0}]}},
              {"Parameter": {"ParameterID": "HapticIntensityControl", "Time": 1}}
            ]}
            """
        )

        XCTAssertEqual(decoded.pattern.parameterCurves, [])
        XCTAssertEqual(decoded.pattern.dynamicParameters, [])
    }

    func testWarnsAboutWhatDoesNotPlay() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Event": {"EventType": "AudioContinuous", "EventDuration": 1}},
              {"Event": {"EventType": "AudioCustom", "EventWaveformPath": "clip.wav", "EventWaveformLoopEnabled": true,
                "EventParameters": [{"ParameterID": "AudioPan", "ParameterValue": 1}]}},
              {"Event": {"EventType": "AudioCustom"}},
              {"Parameter": {"ParameterID": "AudioPitchControl", "Time": 0, "ParameterValue": 0.5}}
            ]}
            """
        )

        XCTAssertEqual(decoded.media, [MediaClip(link: "clip.wav", start: 0, duration: nil, volume: 1)])
        XCTAssertEqual(decoded.pattern, HapticPattern(events: []))
        XCTAssertEqual(decoded.warnings, [
            "EventWaveformLoopEnabled doesn't apply: audio plays once, without an envelope",
            "The event parameter \"AudioPan\" doesn't play",
            "An audio event without an EventWaveformPath doesn't play",
            "The parameter \"AudioPitchControl\" doesn't apply",
            "Events of type \"AudioContinuous\" don't play",
        ])
    }

    func testWarnsOnceAboutEachThing() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              {"Event": {"EventType": "AudioContinuous"}},
              {"Event": {"EventType": "AudioContinuous"}}
            ]}
            """
        )

        XCTAssertEqual(decoded.warnings, ["Events of type \"AudioContinuous\" don't play"])
    }

    func testReadsTheFilesAStudioExportPlaysAlong() throws {
        let decoded = try parse(
            """
            {"Version": 1, "Metadata": {"Project": "Demo", "Created": "03 December 2026",
              "Description": "A Hapticlabs Track converted to an AHAP file.\\nPROJECT_NAME=Demo\\nTRACK_NAME=Track\\nTOTAL_DURATION=2\\nAUDIO_FILES=[clip.wav]\\nAHAP_FILES=[pattern_2_Track.ahap, pattern_3_Track.ahap]\\nABSOLUTE_FREQUENCIES=1"},
              "Pattern": []}
            """
        )

        XCTAssertEqual(decoded.supportingFiles, ["pattern_2_Track.ahap", "pattern_3_Track.ahap"])
    }

    func testADescriptionListsNoFilesUnlessItHasTheirLine() {
        XCTAssertEqual(supportingFiles(of: "AHAP_FILES=[]"), [])
        XCTAssertEqual(supportingFiles(of: "Plays along with AHAP_FILES=[a.ahap]"), [])
        XCTAssertEqual(supportingFiles(of: "AHAP_FILES=a.ahap"), [])
        XCTAssertEqual(supportingFiles(of: ""), [])
        XCTAssertEqual(supportingFiles(of: "  AHAP_FILES=[ a.ahap ,b.ahap,, ]\nAHAP_FILES=[c.ahap]"), ["a.ahap", "b.ahap"])
    }

    func testFailsForFilesThatAreNoPatterns() throws {
        XCTAssertThrowsError(try parse("not JSON"))
        XCTAssertThrowsError(try parse(#"{"Version": 1}"#)) { XCTAssertTrue($0 is NotAnAhapFile) }
        XCTAssertThrowsError(try parse(#"{"Pattern": {}}"#)) { XCTAssertTrue($0 is NotAnAhapFile) }
        XCTAssertEqual(try parse(#"{"Pattern": []}"#), DecodedAhap(pattern: HapticPattern(events: []), media: [], supportingFiles: [], warnings: []))
    }

    func testIgnoresEntriesAndValuesItDoesNotKnow() throws {
        let decoded = try parse(
            """
            {"Pattern": [
              "not an entry",
              {"Unknown": {"Time": 1}},
              {"Event": {"EventType": "HapticTransient", "Time": "soon", "EventParameters": [
                {"ParameterID": "HapticIntensity", "ParameterValue": "loud"}, "not a parameter"]}}
            ]}
            """
        )

        XCTAssertEqual(decoded.pattern.events, [HapticEvent(kind: .transient, time: 0, intensity: 1, sharpness: 0.5)])
        XCTAssertEqual(decoded.warnings, [])
    }
}
