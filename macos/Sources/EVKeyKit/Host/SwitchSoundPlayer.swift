import AVFoundation
import Foundation

public enum SwitchSoundCue: String, CaseIterable, Equatable, Sendable {
    case shared = "switch-shared"
    case vietnamese = "switch-vi"
    case english = "switch-en"

    public var resourceName: String { rawValue }
}

@MainActor
public final class SwitchSoundPlayer {
    public static let shared = SwitchSoundPlayer()

    private var activePlayer: AVAudioPlayer?
    private var cachedData: [SwitchSoundCue: Data] = [:]

    public init() {}

    public static func cue(
        forMode mode: ToggleSoundMode,
        isEnglish: Bool,
        isAutomaticAppSwitch: Bool,
        soundOnAppSwitch: Bool
    ) -> SwitchSoundCue? {
        if mode == .off { return nil }
        if isAutomaticAppSwitch && !soundOnAppSwitch { return nil }
        switch mode {
        case .off:
            return nil
        case .single:
            return .shared
        case .perLanguage:
            return isEnglish ? .english : .vietnamese
        }
    }

    public func play(
        mode: ToggleSoundMode,
        isEnglish: Bool,
        isAutomaticAppSwitch: Bool,
        soundOnAppSwitch: Bool
    ) {
        guard let cue = Self.cue(
            forMode: mode,
            isEnglish: isEnglish,
            isAutomaticAppSwitch: isAutomaticAppSwitch,
            soundOnAppSwitch: soundOnAppSwitch
        ) else { return }
        preview(cue)
    }

    public func preview(_ cue: SwitchSoundCue) {
        guard let data = loadData(for: cue) else { return }
        activePlayer?.stop()
        activePlayer = nil
        do {
            let player = try AVAudioPlayer(data: data)
            player.prepareToPlay()
            player.play()
            activePlayer = player
        } catch {
            activePlayer = nil
        }
    }

    public static func resourceURL(for cue: SwitchSoundCue) -> URL? {
        let name = cue.resourceName
        let fm = FileManager.default

        func findInBundle(_ bundle: Bundle?) -> URL? {
            guard let bundle else { return nil }
            return bundle.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
                ?? bundle.url(forResource: name, withExtension: "wav")
        }

        for bundleName in ["EVKey_EVKeyKit.bundle", "EVKeyKit_EVKeyKit.bundle"] {
            if let resURL = Bundle.main.resourceURL?.appendingPathComponent(bundleName),
               fm.fileExists(atPath: resURL.path),
               let url = findInBundle(Bundle(url: resURL)) {
                return url
            }

            let mainBundleSide = Bundle.main.bundleURL.appendingPathComponent(bundleName)
            if fm.fileExists(atPath: mainBundleSide.path),
               let url = findInBundle(Bundle(url: mainBundleSide)) {
                return url
            }
        }

        if let url = findInBundle(Bundle.main) {
            return url
        }

        return findInBundle(Bundle.module)
    }

    public func loadData(for cue: SwitchSoundCue) -> Data? {
        if let cached = cachedData[cue] {
            return cached
        }
        guard let url = Self.resourceURL(for: cue),
              let data = try? Data(contentsOf: url),
              !data.isEmpty else {
            return nil
        }
        cachedData[cue] = data
        return data
    }
}
