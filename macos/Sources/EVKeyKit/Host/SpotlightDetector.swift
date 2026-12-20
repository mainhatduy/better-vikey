import AppKit
import ApplicationServices
import os

/// Tracks macOS Spotlight (`com.apple.Spotlight` and macOS 27 `com.apple.campo`) without
/// `NSWorkspace` activation notifications, since Spotlight runs as an `LSUIElement` panel.
/// All mutable PID state is lock-protected so the event tap never races with main-thread updates.
final class SpotlightDetector {
    static let bundleIDs: Set<String> = [
        "com.apple.Spotlight",
        "com.apple.campo",
        "com.apple.CampoRemoteService",
    ]
    private static let textRoles: Set<String> = ["AXTextField", "AXSearchField", "AXComboBox", "AXTextArea"]
    private static let secureSubrole = "AXSecureTextField"
    private static let emptyRefreshIntervalNs: UInt64 = 2_000_000_000

    static func shouldProbeFocusedElement(
        target: Int64,
        isSpotlightTarget: Bool,
        hasVisibleWindow: () -> Bool
    ) -> Bool {
        if target > 0 && isSpotlightTarget {
            return true
        }
        return hasVisibleWindow()
    }

    static func isSpotlightBundleID(_ id: String?) -> Bool {
        guard let id else { return false }
        return bundleIDs.contains(id)
    }

    struct State {
        var spotlightPIDs: Set<pid_t> = []
        var nonSpotlightPIDs: Set<pid_t> = []
        var lastRefreshUptime: UInt64 = 0
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        launchObserver = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            let pid = app.processIdentifier
            guard pid > 0 else { return }
            let isSpotlight = Self.isSpotlightBundleID(app.bundleIdentifier)
            self?.state.withLock {
                if isSpotlight {
                    $0.spotlightPIDs.insert(pid)
                    $0.nonSpotlightPIDs.remove(pid)
                } else {
                    $0.spotlightPIDs.remove(pid)
                    $0.nonSpotlightPIDs.insert(pid)
                }
            }
        }
        terminateObserver = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            let pid = app.processIdentifier
            guard pid > 0 else { return }
            self?.state.withLock {
                $0.spotlightPIDs.remove(pid)
                $0.nonSpotlightPIDs.remove(pid)
            }
        }
        reloadRunningPIDs()
    }

    func setTrusted(_ trusted: Bool) {
        if trusted {
            reloadRunningPIDs()
        } else {
            state.withLock {
                $0.spotlightPIDs.removeAll()
                $0.nonSpotlightPIDs.removeAll()
            }
        }
    }

    /// Returns the focused Spotlight text `AXUIElement` only when the current key edit targets Spotlight.
    /// Because Spotlight is an `LSUIElement` panel, `eventTargetUnixProcessID` at `headInsertEventTap`
    /// can still report the underlying active app's PID (or `<= 0`) while Spotlight has focus.
    func focusedTextElement(target: Int64) -> AXUIElement? {
        guard AXIsProcessTrusted() else { return nil }
        let isSpotlightTarget = target > 0 && isSpotlightPID(pid_t(target))
        let shouldProbe = Self.shouldProbeFocusedElement(
            target: target,
            isSpotlightTarget: isSpotlightTarget,
            hasVisibleWindow: {
                let pids = currentSpotlightPIDs()
                return !pids.isEmpty && hasVisibleSpotlightWindow(pids: pids)
            }
        )
        guard shouldProbe else { return nil }
        return readFocusedSpotlightElement()
    }

    private func currentSpotlightPIDs() -> Set<pid_t> {
        let now = DispatchTime.now().uptimeNanoseconds
        var pids = state.withLock { s -> Set<pid_t> in
            if s.spotlightPIDs.isEmpty && now &- s.lastRefreshUptime >= Self.emptyRefreshIntervalNs {
                s.lastRefreshUptime = now
                return []
            }
            return s.spotlightPIDs
        }
        let hasDeadPID = pids.contains { kill($0, 0) == -1 && errno == ESRCH }
        if hasDeadPID || (pids.isEmpty && state.withLock { $0.spotlightPIDs.isEmpty && $0.lastRefreshUptime == now }) {
            reloadRunningPIDs()
            pids = state.withLock { $0.spotlightPIDs }
        }
        return pids
    }

    private func isSpotlightPID(_ pid: pid_t) -> Bool {
        let cached: Bool? = state.withLock {
            if $0.spotlightPIDs.contains(pid) { return true }
            if $0.nonSpotlightPIDs.contains(pid) { return false }
            return nil
        }
        if let cached { return cached }

        let matched = Self.isSpotlightBundleID(NSRunningApplication(processIdentifier: pid)?.bundleIdentifier)
        state.withLock {
            if matched {
                $0.spotlightPIDs.insert(pid)
            } else {
                if $0.nonSpotlightPIDs.count > 256 { $0.nonSpotlightPIDs.removeAll() }
                $0.nonSpotlightPIDs.insert(pid)
            }
        }
        return matched
    }

    private func reloadRunningPIDs() {
        let found = Set(Self.bundleIDs.flatMap {
            NSRunningApplication.runningApplications(withBundleIdentifier: $0)
                .map(\.processIdentifier)
                .filter { $0 > 0 }
        })
        let now = DispatchTime.now().uptimeNanoseconds
        state.withLock {
            $0.spotlightPIDs = found
            $0.nonSpotlightPIDs.subtract(found)
            $0.lastRefreshUptime = now
        }
    }

    private func hasVisibleSpotlightWindow(pids: Set<pid_t>) -> Bool {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else {
            return false
        }
        for info in list {
            guard let owner = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  let alpha = (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue,
                  alpha > 0,
                  pids.contains(owner) || isSpotlightPID(owner) else {
                continue
            }
            return true
        }
        return false
    }

    private func readFocusedSpotlightElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.05)
        var out: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &out) == .success,
              let raw = out, CFGetTypeID(raw) == AXUIElementGetTypeID() else {
            return nil
        }
        let element = raw as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.05)
        var focusedPID: pid_t = 0
        guard AXUIElementGetPid(element, &focusedPID) == .success, focusedPID > 0,
              isSpotlightPID(focusedPID) else {
            return nil
        }
        var roleOut: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleOut) == .success,
              let role = roleOut as? String, Self.textRoles.contains(role) else {
            return nil
        }
        var subroleOut: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subroleOut) == .success,
           let subrole = subroleOut as? String, subrole == Self.secureSubrole {
            return nil
        }
        return element
    }
}
