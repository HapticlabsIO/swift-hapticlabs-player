Pod::Spec.new do |s|
    s.name             = 'HapticlabsPlayer'
    s.version          = '0.3.0'
    s.summary          = 'Plays AHAP files, with their audio, and predefined haptics on iOS.'
    s.description      = <<-DESC
        HapticlabsPlayer plays .ahap files, Apple's format of Core Haptics patterns, together with the .ahap files and the audio they reference, as Hapticlabs Studio exports them. It seeks into them, scales their intensity, sharpness and duration, preloads them for low latency and reads their metadata, and plays iOS's predefined haptic effects.
    DESC
    s.homepage         = 'https://github.com/HapticlabsIO/swift-hapticlabs-player'
    s.license          = { :type => 'MIT', :file => 'LICENSE' }
    s.author           = 'Hapticlabs GmbH'
    s.source           = { :git => 'https://github.com/HapticlabsIO/swift-hapticlabs-player.git', :tag => "v#{s.version}" }
    s.ios.deployment_target = '15.0'
    s.swift_version    = '5.9'
    s.source_files     = 'Sources/HapticlabsPlayer/**/*.swift'
    # Not on CocoaPods trunk, which is read-only: Podfiles add it with :git, see the README
    s.dependency 'HapticsEngine', '~> 0.1.0'
end
