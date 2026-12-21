import AVFoundation
import CEVKeyCore
import Foundation
@testable import EVKeyKit

func runSwitchSoundChecks() {
    // FFI round-trip for toggleSoundMode and toggleSoundOnAppSwitch.
    check(evkey_toggle_sound_mode_clamp(0) == 0, "clamp(0) == 0")
    check(evkey_toggle_sound_mode_clamp(1) == 1, "clamp(1) == 1")
    check(evkey_toggle_sound_mode_clamp(2) == 2, "clamp(2) == 2")
    check(evkey_toggle_sound_mode_clamp(99) == 0, "clamp(99) == 0")
    check(ToggleSoundMode(clamping: 99) == .off, "ToggleSoundMode(clamping: 99) == .off")

    for mode in [ToggleSoundMode.off, .single, .perLanguage] {
        for onAppSwitch in [false, true] {
            let dir = FileManager.default.temporaryDirectory
                .appendingPathComponent("evkit-sound-\(UUID().uuidString)").path
            do {
                try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
                var settings = EVSettings.defaults
                settings.toggleSoundMode = mode
                settings.toggleSoundOnAppSwitch = onAppSwitch
                try SettingsStore.save(directory: dir, settings: settings, macros: [:])
                let loaded = try SettingsStore.load(directory: dir)
                check(loaded.settings.toggleSoundMode == mode, "FFI round-trip mode \(mode)")
                check(loaded.settings.toggleSoundOnAppSwitch == onAppSwitch, "FFI round-trip onAppSwitch \(onAppSwitch)")
                check(loaded.settings.toggleSound == (mode != .off), "legacy toggleSound synced on save for \(mode)")
                if let session = CoreSession(directory: dir) {
                    check(session.toggleSoundMode == mode, "CoreSession toggleSoundMode \(mode)")
                    check(session.toggleSoundOnAppSwitch == onAppSwitch, "CoreSession toggleSoundOnAppSwitch \(onAppSwitch)")
                } else {
                    check(false, "CoreSession init failed for \(mode)")
                }
            } catch {
                check(false, "switch sound FFI round-trip threw: \(error)")
            }
            try? FileManager.default.removeItem(atPath: dir)
        }
    }

    // SwitchSoundPlayer.cue(...) matrix.
    MainActor.assumeIsolated {
        for isEnglish in [false, true] {
            for isAuto in [false, true] {
                for onAppSwitch in [false, true] {
                    check(
                        SwitchSoundPlayer.cue(forMode: .off, isEnglish: isEnglish, isAutomaticAppSwitch: isAuto, soundOnAppSwitch: onAppSwitch) == nil,
                        ".off always returns nil"
                    )
                }
            }
        }

        check(SwitchSoundPlayer.cue(forMode: .single, isEnglish: false, isAutomaticAppSwitch: false, soundOnAppSwitch: false) == .shared, ".single manual VI -> .shared")
        check(SwitchSoundPlayer.cue(forMode: .single, isEnglish: true, isAutomaticAppSwitch: false, soundOnAppSwitch: false) == .shared, ".single manual EN -> .shared")
        check(SwitchSoundPlayer.cue(forMode: .single, isEnglish: true, isAutomaticAppSwitch: true, soundOnAppSwitch: false) == nil, ".single auto with app switch off -> nil")
        check(SwitchSoundPlayer.cue(forMode: .single, isEnglish: true, isAutomaticAppSwitch: true, soundOnAppSwitch: true) == .shared, ".single auto with app switch on -> .shared")

        check(SwitchSoundPlayer.cue(forMode: .perLanguage, isEnglish: false, isAutomaticAppSwitch: false, soundOnAppSwitch: false) == .vietnamese, ".perLanguage manual VI -> .vietnamese")
        check(SwitchSoundPlayer.cue(forMode: .perLanguage, isEnglish: true, isAutomaticAppSwitch: false, soundOnAppSwitch: false) == .english, ".perLanguage manual EN -> .english")
        check(SwitchSoundPlayer.cue(forMode: .perLanguage, isEnglish: false, isAutomaticAppSwitch: true, soundOnAppSwitch: false) == nil, ".perLanguage auto VI with app switch off -> nil")
        check(SwitchSoundPlayer.cue(forMode: .perLanguage, isEnglish: true, isAutomaticAppSwitch: true, soundOnAppSwitch: false) == nil, ".perLanguage auto EN with app switch off -> nil")
        check(SwitchSoundPlayer.cue(forMode: .perLanguage, isEnglish: false, isAutomaticAppSwitch: true, soundOnAppSwitch: true) == .vietnamese, ".perLanguage auto VI with app switch on -> .vietnamese")
        check(SwitchSoundPlayer.cue(forMode: .perLanguage, isEnglish: true, isAutomaticAppSwitch: true, soundOnAppSwitch: true) == .english, ".perLanguage auto EN with app switch on -> .english")

        // Missing resource lookup returns nil without trapping.
        check(SwitchSoundPlayer.resourceURL(named: "missing-switch-cue") == nil, "missing-switch-cue returns nil")

        // Resource loading and WAV validity check.
        let player = SwitchSoundPlayer()
        for cue in SwitchSoundCue.allCases {
            let data = player.loadData(for: cue)
            check(data != nil && !(data?.isEmpty ?? true), "WAV data loaded for \(cue.resourceName)")
            if let data {
                do {
                    let avPlayer = try AVAudioPlayer(data: data)
                    check(avPlayer.duration >= 0.05 && avPlayer.duration <= 0.30, "WAV duration in [0.05, 0.30]s for \(cue.resourceName): \(avPlayer.duration)")
                } catch {
                    check(false, "AVAudioPlayer failed to parse \(cue.resourceName): \(error)")
                }
            }
        }
    }
}
