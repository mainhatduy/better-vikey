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
        resourceURL(named: cue.resourceName)
    }

    public static func resourceURL(named name: String) -> URL? {
        let fm = FileManager.default
        let bundleNames = ["EVKey_EVKeyKit.bundle", "EVKeyKit_EVKeyKit.bundle"]

        func findInBundle(_ bundle: Bundle?) -> URL? {
            guard let bundle else { return nil }
            return bundle.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
                ?? bundle.url(forResource: name, withExtension: "wav")
        }

        func findInBundleURL(_ url: URL?) -> URL? {
            guard let url, fm.fileExists(atPath: url.path) else { return nil }
            return findInBundle(Bundle(url: url))
        }

        for bundleName in bundleNames {
            if let url = findInBundleURL(Bundle.main.resourceURL?.appendingPathComponent(bundleName)) {
                return url
            }
        }

        for bundleName in bundleNames {
            if let url = findInBundleURL(Bundle.main.bundleURL.appendingPathComponent(bundleName)) {
                return url
            }
        }

        let classBundle = Bundle(for: SwitchSoundPlayer.self)
        if let url = findInBundle(classBundle) {
            return url
        }
        for bundleName in bundleNames {
            if let url = findInBundleURL(classBundle.resourceURL?.appendingPathComponent(bundleName)) {
                return url
            }
            if let url = findInBundleURL(classBundle.bundleURL.appendingPathComponent(bundleName)) {
                return url
            }
        }

        return findInBundle(Bundle.main)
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
