# HapticlabsPlayer

`HapticlabsPlayer` plays [.ahap](https://developer.apple.com/documentation/corehaptics/representing-haptic-patterns-in-ahap-files) files, Apple's format of Core Haptics patterns, on iOS: haptics, together with the audio files they name and the further .ahap files they list, as [Hapticlabs Studio](https://www.hapticlabs.io/) exports them. It also plays iOS's predefined haptics. It builds on [`HapticsEngine`](https://github.com/HapticlabsIO/swift-haptics-engine), which plays, seeks into, scales and caches what the files decode to.

## Installation

### Swift Package Manager

In Xcode, choose **File > Add Package Dependencies…** and enter:

```
https://github.com/HapticlabsIO/swift-hapticlabs-player.git
```

Or add it to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/HapticlabsIO/swift-hapticlabs-player.git", from: "0.3.0")
],
targets: [
    .target(
        name: "YourTarget",
        dependencies: [.product(name: "HapticlabsPlayer", package: "swift-hapticlabs-player")]
    )
]
```

### CocoaPods

CocoaPods trunk has been read-only since December 2, 2026, so the last version on it is 0.2.2, which plays without the engine:

```ruby
pod 'HapticlabsPlayer', '~> 0.2.2'
```

For later versions, point your Podfile at this repository and at the engine's, which isn't on trunk:

```ruby
pod 'HapticlabsPlayer', :git => 'https://github.com/HapticlabsIO/swift-hapticlabs-player.git', :tag => 'v0.3.0'
pod 'HapticsEngine', :git => 'https://github.com/HapticlabsIO/swift-haptics-engine.git', :tag => 'v0.1.0'
```

## What `HapticlabsPlayer` plays

- **Haptic events:** `HapticTransient` and `HapticContinuous` events, with their `HapticIntensity`, `HapticSharpness`, `AttackTime`, `DecayTime`, `ReleaseTime` and `Sustained` parameters, as Core Haptics plays them. Like Core Haptics, it clamps values to their ranges and plays the default where an event has none.
- **Dynamic parameters and parameter curves:** `Parameter` entries set a parameter from their time on, and `ParameterCurve` entries ramp it linearly from control point to control point, jumping where two points are at the same time. They apply to all events of their file. `HapticIntensityControl` multiplies intensities, `HapticSharpnessControl` adds to the sharpness of continuous events, and `HapticAttackTimeControl`, `HapticDecayTimeControl` and `HapticReleaseTimeControl` add to the envelope times. `AudioVolumeControl` multiplies the volume of audio events that start after it.
- **Audio:** `AudioCustom` events, each playing the audio file at its `EventWaveformPath` from its `Time`, at its `AudioVolume`, cut off after its `EventDuration` if it has one. All of them play together. The path is one of:
  - a path relative to the .ahap file's directory, such as `chime.wav` or `../sounds/chime.wav`. For an .ahap file in the app's resources, it's a path in the resources, otherwise in the filesystem
  - an absolute path in the filesystem, a file URL or an http(s) URL

  The audio files have to be in a format AVFoundation decodes. Their audio is extracted once and [cached](https://github.com/HapticlabsIO/swift-haptics-engine#caching). If one of them can't be read, the haptics play alone.
- **Further .ahap files:** A file plays along with the .ahap files its `Metadata`'s `Description` lists in a line such as `AHAP_FILES=[pattern_2.ahap,pattern_3.ahap]`, relative to its directory. This is how Hapticlabs Studio exports haptics that take several Core Haptics patterns. Each file has its own parameters and curves.
- **Predefined haptics:** iOS's impact, notification and selection feedback, by name.

What doesn't play is logged as a warning: `AudioContinuous` events, the `AudioPitch`, `AudioPan` and `AudioBrightness` parameters, the audio controls other than `AudioVolumeControl`, `EventWaveformLoopEnabled` and `EventWaveformUseVolumeEnvelope`. Hapticlabs Studio writes the line `ABSOLUTE_FREQUENCIES=1` for its Android player, which plays sharpness as the frequency of an iPhone: on iOS, sharpness plays as it is.

Each .ahap file plays as a Core Haptics pattern, and Core Haptics mixes the patterns of a playback with those playing already. Devices without haptics, such as iPads, play the audio alone.

## Public Member Functions

Get the player with `HapticlabsPlayer.shared` and call it from the main actor. It is a `HapticPlayer` of `HapticsEngine`, so its functions behave as [the engine's README](https://github.com/HapticlabsIO/swift-haptics-engine#hapticplayer) describes them, including caching and how playbacks mix.

```swift
import HapticlabsPlayer

let player = HapticlabsPlayer.shared
player.preload(path: "haptics/heartbeat.ahap")
let abort = player.play(path: "haptics/heartbeat.ahap", amplitudeScale: 0.5) { /* completed or aborted */ }
```

### `func play`

```swift
func play(
    path: String,
    seek: TimeInterval = 0,
    amplitudeScale: Double = 1,
    frequencyOffset: Double = 0,
    durationScale: Double = 1,
    audioVolume: Double = 1,
    onStart: @escaping @MainActor (PlaybackStart) -> Void = { _ in },
    completion: @escaping @MainActor () -> Void
) -> @MainActor () -> Void
```

Plays an .ahap file, and returns a closure that aborts the playback.

- `path`: The path to the .ahap file. Can be an absolute path in the filesystem or a path in the app's resources, with its extension.
- `seek`: Where to start playing, in seconds after the start of the playback.
- `amplitudeScale`, `durationScale`: What to multiply the intensities and durations of the haptics with. `durationScale` stretches the audio too, by 0.5 to 2, keeping its pitch.
- `frequencyOffset`: What to add to the sharpness of the haptics, from -1 to 1. It stays from 0 to 1.
- `audioVolume`: The volume of the audio, from 0 for silence to 1 for the volumes the file sets.
- `onStart`: Called when the playback starts, with the `PlaybackStart` that what plays along can follow, such as the [video views](https://github.com/HapticlabsIO/swift-haptics-engine#video-views) of `HapticsEngineVideo`.
- `completion`: Called when the playback is complete or aborted.

[How the options change the haptics](https://github.com/HapticlabsIO/swift-haptics-engine#how-the-options-change-the-haptics) is the engine's: it scales and seeks into the patterns, which then play as Core Haptics plays them.

### `func getMetadata(path: String, completion: @escaping @MainActor (HapticMetadata?) -> Void)`

Gets what an .ahap file plays, or `nil` if it can't be read: the `mediaPaths` of its audio events, its `duration` until both its haptics and its audio end, and whether its audio files have audio (`referencesAudio`) and video (`referencesVideo`).

### `func preload(path: String, completion: @escaping @MainActor () -> Void = {})`

Preloads an .ahap file for low-latency playback, and keeps it in memory until `unload` or `unloadAll`.

### `func unload(path: String)` and `func unloadAll()`

Unload one or all preloaded .ahap files. Their cached audio stays on disk.

### `func clearCache()`

Deletes the extracted audio from disk, that of all the app's players.

### `var supportsHaptics: Bool`

Whether the device plays haptics.

### `var isHapticsMuted: Bool`, `var isAudioMuted: Bool`

Whether the haptics, or the audio, of all the app's players are silent. Both are `false` to begin with.

### `func playPredefinedIOSVibration(_ name: String)`

Plays one of iOS's predefined haptics: `"light"`, `"medium"`, `"heavy"`, `"rigid"` or `"soft"` for an impact, `"error"`, `"warning"` or `"success"` for a notification, or `"selection"`.

### Upgrading from 0.2

The functions of 0.2 still work and are deprecated: `playAHAP(ahapPath:onCompletion:onFailure:)` plays like `play(path:completion:)`, adding the `.ahap` extension to paths without one, but no longer calls `onFailure`: a file that can't be read plays nothing, completes right away and is logged. `setHapticsMute(mute:)`, `setAudioMute(mute:)`, `isHapticsMuted()` and `isAudioMuted()` are the `isHapticsMuted` and `isAudioMuted` properties now. `HapticlabsPlayer()` still creates a player, which shares the engine and the preloaded files with `shared`, as all players do.

## Example app

[`Examples/HapticlabsPlayerExample`](Examples/HapticlabsPlayerExample) is an app that plays the .ahap files in its resources with the options of `play`, preloads them, and plays predefined haptics. Open it in Xcode and run it on an iPhone, as the simulator doesn't play haptics.

## Development

- To build against a local `HapticsEngine` instead of the released one, for changes not released yet, set `HAPTICS_ENGINE_DIR` to the path of a [swift-haptics-engine](https://github.com/HapticlabsIO/swift-haptics-engine) checkout, as in `HAPTICS_ENGINE_DIR=../swift-haptics-engine swift test`. `xcodebuild` and Xcode read it too, when started from a shell that sets it.
- `swift test` on macOS runs all tests. They cover reading .ahap files, decoding the example files with the files and audio they list, and playing them.
- Elsewhere, such as on Linux, `docker run --rm -v "$PWD:/src" -v "$PWD/../swift-haptics-engine:/engine" -e HAPTICS_ENGINE_DIR=/engine -w /src swift:6.1-noble swift test` runs the tests that don't need Apple's frameworks.
- [The CI workflow](.github/workflows/ci.yml) runs the tests on macOS and builds the package and the pod for iOS for each pull request to `main`.

## Releasing

Swift packages are released by their git tags. Bump the version in [HapticlabsPlayer.podspec](HapticlabsPlayer.podspec) in a pull request. When it lands on `main`, [the release workflow](.github/workflows/release.yml) tags that commit with the version and a `v` prefix, such as `v0.3.0`, and creates a GitHub release for it. Running the workflow manually on `main` releases a version that is in the podspec already. Then update the packages that build on this one, as [AGENTS.md](AGENTS.md) lists them.

## About Hapticlabs

This library is made by [Hapticlabs](https://hapticlabs.io). Hapticlabs Studio exports haptics as .ahap files that this library plays.
