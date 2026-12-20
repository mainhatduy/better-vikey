import AppKit
import EVKeyKit
import Foundation

/// Launch switches for screenshots. `EVKEY_DEBUG_SHOW=popup|settings|banner` opens that surface at launch;
/// `EVKEY_DEBUG_BANNER=<app name>` sets the app named in the debug banner.
enum DebugOptions {
    static let show: String? = ProcessInfo.processInfo.environment["EVKEY_DEBUG_SHOW"]
    static let bannerApp: String? = ProcessInfo.processInfo.environment["EVKEY_DEBUG_BANNER"]
    static let tab: String? = ProcessInfo.processInfo.environment["EVKEY_DEBUG_TAB"]
    static let screenshotPath: String? = ProcessInfo.processInfo.environment["EVKEY_DEBUG_SCREENSHOT"]
    static let language: UILanguage? = ProcessInfo.processInfo.environment["EVKEY_DEBUG_LANG"].flatMap(UILanguage.init(rawValue:))

    /// `--settings` or `EVKEY_DEBUG_SHOW=settings` opens Bảng điều khiển at launch.
    static var opensSettingsAtLaunch: Bool {
        show == "settings" || CommandLine.arguments.contains("--settings")
    }

    @MainActor
    static func capture(_ window: NSWindow, to path: String) {
        window.layoutIfNeeded()
        guard let view = window.contentView?.superview ?? window.contentView else { return }
        view.layoutSubtreeIfNeeded()
        let bounds = view.bounds
        guard bounds.width > 0, bounds.height > 0,
              let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        view.cacheDisplay(in: bounds, to: rep)
        let finalRep: NSBitmapImageRep
        if !window.isOpaque {
            let dark = window.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let bg = dark ? NSColor(white: 0.14, alpha: 1) : NSColor(white: 0.94, alpha: 1)
            let composed = NSImage(size: bounds.size)
            composed.lockFocus()
            bg.setFill()
            bounds.fill()
            rep.draw(in: bounds)
            composed.unlockFocus()
            if let tiff = composed.tiffRepresentation, let bmp = NSBitmapImageRep(data: tiff) {
                finalRep = bmp
            } else {
                finalRep = rep
            }
        } else {
            finalRep = rep
        }
        guard let data = finalRep.representation(using: .png, properties: [:]) else { return }
        try? data.write(to: URL(fileURLWithPath: path))
    }
}
