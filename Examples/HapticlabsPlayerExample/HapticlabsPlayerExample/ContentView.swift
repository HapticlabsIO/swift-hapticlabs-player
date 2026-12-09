//
//  ContentView.swift
//  HapticlabsPlayerExample
//
//  Created by Michi on 15.01.26.
//
import HapticlabsPlayer
import HapticsEngine
import SwiftUI

/// The .ahap files in the app's resources, as paths the player takes.
private let ahapPaths = ["AHAP/Button.ahap", "AHAP/CatPurring.ahap"]

struct ContentView: View {
    private let player = HapticlabsPlayer.shared

    @State private var seek = 0.0
    @State private var amplitudeScale = 1.0
    @State private var frequencyOffset = 0.0
    @State private var durationScale = 1.0
    @State private var audioVolume = 1.0
    @State private var hapticsMuted = false
    @State private var audioMuted = false
    @State private var statusMessage = ""
    @State private var abortPlayback: @MainActor () -> Void = {}

    var body: some View {
        Form {
            Section("Predefined haptics") {
                HStack {
                    ForEach(["light", "medium", "heavy", "success"], id: \.self) { name in
                        Button(name.capitalized) { player.playPredefinedIOSVibration(name) }
                            .buttonStyle(.bordered)
                    }
                }
            }

            Section("Options of play") {
                optionSlider("Seek", value: $seek, in: 0...3, format: "%.1f s")
                optionSlider("Amplitude scale", value: $amplitudeScale, in: 0...2, format: "%.2f")
                optionSlider("Frequency offset", value: $frequencyOffset, in: -1...1, format: "%.2f")
                optionSlider("Duration scale", value: $durationScale, in: 0.5...2, format: "%.2f")
                optionSlider("Audio volume", value: $audioVolume, in: 0...1, format: "%.2f")
                Toggle("Mute haptics", isOn: $hapticsMuted)
                    .onChange(of: hapticsMuted) { player.isHapticsMuted = $0 }
                Toggle("Mute audio", isOn: $audioMuted)
                    .onChange(of: audioMuted) { player.isAudioMuted = $0 }
            }

            Section("Files") {
                ForEach(ahapPaths, id: \.self) { path in
                    HStack {
                        Text(path.replacingOccurrences(of: "AHAP/", with: ""))
                        Spacer()
                        Button("Preload") { preload(path) }
                            .buttonStyle(.bordered)
                        Button("Play") { play(path) }
                            .buttonStyle(.borderedProminent)
                    }
                }
                Button("Abort playback") { abortPlayback() }
                Button("Unload all", role: .destructive) {
                    player.unloadAll()
                    status("Unloaded")
                }
            }

            Section {
                Text(statusMessage)
                    .font(.footnote)
                    .foregroundColor(.gray)
            }
        }
    }

    private func optionSlider(_ title: String, value: Binding<Double>, in range: ClosedRange<Double>, format: String) -> some View {
        VStack(alignment: .leading) {
            Text("\(title): \(String(format: format, value.wrappedValue))")
            Slider(value: value, in: range)
        }
    }

    private func play(_ path: String) {
        abortPlayback = player.play(
            path: path,
            seek: seek,
            amplitudeScale: amplitudeScale,
            frequencyOffset: frequencyOffset,
            durationScale: durationScale,
            audioVolume: audioVolume,
            onStart: { _ in status("Playing \(path)") }
        ) {
            status("Playback completed")
        }
    }

    private func preload(_ path: String) {
        player.preload(path: path) {
            player.getMetadata(path: path) { metadata in
                guard let metadata else {
                    status("\(path) can't be read")
                    return
                }
                status("Preloaded \(path): \(String(format: "%.2f", metadata.duration)) s, \(metadata.mediaPaths.count) audio file(s)")
            }
        }
    }

    private func status(_ message: String) {
        statusMessage = message
    }
}

#Preview {
    ContentView()
}
