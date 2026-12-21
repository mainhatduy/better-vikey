import AppKit
import ApplicationServices
import os

/// Tracks macOS Spotlight (`com.apple.Spotlight` and macOS 27 `com.apple.campo`) without
/// `NSWorkspace` activation notifications, since Spotlight runs as an `LSUIElement` panel.
/// All mutable state is lock-protected so the event tap never races with main-thread updates.
public final class SpotlightDetector {
    public static let canonicalBundleID = "com.apple.Spotlight"
    public static let canonicalAppName = "Spotlight"
    public static let bundleIDs: Set<String> = [
        "com.apple.Spotlight",
        "com.apple.campo",
        "com.apple.CampoRemoteService",
    ]
    static let canonicalAppInfo = RunningAppInfo(bundleID: canonicalBundleID, name: canonicalAppName)
    private static let textRoles: Set<String> = ["AXTextField", "AXSearchField", "AXComboBox", "AXTextArea"]
    private static let secureSubrole = "AXSecureTextField"
    private static let emptyRefreshIntervalNs: UInt64 = 2_000_000_000
    static let idleArmIntervalNs: UInt64 = 500_000_000
    static let armWindowNs: UInt64 = 1_000_000_000
    private static let periodicCheckIntervalNs: UInt64 = 350_000_000
    private static let shortcutKeycodes: Set<UInt16> = [
        36, 53, 76, // Return, Escape, Keypad Enter
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, // F1-F12
        105, 107, 113, 106, 64, 79, 80, 90, // F13-F20
    ]

    enum FocusTransition: Equatable {
        case entered(RunningAppInfo)
        case exited(RunningAppInfo?)
    }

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

    public static func isSpotlightBundleID(_ id: String?) -> Bool {
        guard let id else { return false }
        return bundleIDs.contains(id)
    }

    public static func canonicalBundleID(for id: String?) -> String? {
        guard let id else { return nil }
        return isSpotlightBundleID(id) ? canonicalBundleID : id
    }

    static func isShortcutKey(keycode: UInt16, flags: CGEventFlags) -> Bool {
        if !flags.intersection([.maskCommand, .maskAlternate, .maskControl, .maskSecondaryFn]).isEmpty {
            return true
        }
        return shortcutKeycodes.contains(keycode)
    }

    static func isShortcutModifier(vk: UInt16, flags: CGEventFlags) -> Bool {
        if !flags.intersection([.maskCommand, .maskAlternate, .maskControl, .maskSecondaryFn]).isEmpty {
            return true
        }
        switch vk {
        case 0xA2, 0xA3, 0xA4, 0xA5, 0x5B, 0x5C:
            return true
        default:
            return false
        }
    }

    struct State {
        var spotlightPIDs: Set<pid_t> = []
        var nonSpotlightPIDs: Set<pid_t> = []
        var lastRefreshUptime: UInt64 = 0
        var inSpotlight = false
        var armedUntil: UInt64 = 0
        var lastKeyUptime: UInt64 = 0
        var underlyingApp: RunningAppInfo?
        var generation: UInt64 = 0
        var core: CoreSession?
        var onTransition: ((RunningAppInfo?, UInt64) -> Void)?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let transitionLock = NSLock()
    private let timerLock = OSAllocatedUnfairLock<DispatchSourceTimer?>(initialState: nil)
    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?

    var currentGeneration: UInt64 {
        state.withLock { $0.generation }
    }

    func start(core: CoreSession? = nil, onTransition: ((RunningAppInfo?, UInt64) -> Void)? = nil) {
        state.withLock {
            $0.core = core
            $0.onTransition = onTransition
        }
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

    @discardableResult
    func activateWorkspaceApp(_ app: RunningAppInfo) -> UInt64 {
        transitionLock.lock()
        let (wasInSpotlight, gen, core, onTransition) = state.withLock {
            s -> (Bool, UInt64, CoreSession?, ((RunningAppInfo?, UInt64) -> Void)?) in
            let previous = s.inSpotlight
            s.inSpotlight = false
            s.underlyingApp = app
            s.generation &+= 1
            return (previous, s.generation, s.core, s.onTransition)
        }
        core?.setForeground(app.bundleID)
        onTransition?(app, gen)
        transitionLock.unlock()
        if wasInSpotlight {
            stopPeriodicCheck()
        }
        return gen
    }

    func consumeFocusCheckDecision(now: UInt64, isShortcut: Bool) -> Bool {
        state.withLock { s in
            let idleElapsed = s.lastKeyUptime != 0 && now &- s.lastKeyUptime >= Self.idleArmIntervalNs
            if isShortcut {
                s.armedUntil = now &+ Self.armWindowNs
            }
            let shouldCheck = s.inSpotlight || now < s.armedUntil || idleElapsed
            s.lastKeyUptime = now
            return shouldCheck
        }
    }

    @discardableResult
    func applyFocusState(_ focused: Bool) -> (transition: FocusTransition, generation: UInt64)? {
        transitionLock.lock()
        defer { transitionLock.unlock() }
        let (result, core, onTransition) = state.withLock {
            s -> ((FocusTransition, UInt64)?, CoreSession?, ((RunningAppInfo?, UInt64) -> Void)?) in
            guard s.inSpotlight != focused else { return (nil, nil, nil) }
            s.inSpotlight = focused
            if focused {
                s.armedUntil = 0
            }
            s.generation &+= 1
            let transition: FocusTransition = focused ? .entered(Self.canonicalAppInfo) : .exited(s.underlyingApp)
            return ((transition, s.generation), s.core, s.onTransition)
        }
        guard let (transition, gen) = result else { return nil }
        switch transition {
        case .entered(let info):
            core?.setForeground(info.bundleID)
            onTransition?(info, gen)
        case .exited(let underlying):
            core?.setForeground(underlying?.bundleID)
            onTransition?(underlying, gen)
        }
        return (transition, gen)
    }

    private func applyAndScheduleFocus(_ focused: Bool) {
        guard let (transition, _) = applyFocusState(focused) else { return }
        switch transition {
        case .entered:
            startPeriodicCheck()
        case .exited:
            stopPeriodicCheck()
        }
    }

    func syncFocusIfNeeded(target: Int64, isShortcut: Bool) {
        let now = DispatchTime.now().uptimeNanoseconds
        guard consumeFocusCheckDecision(now: now, isShortcut: isShortcut) else { return }
        let focused = isSpotlightFocused(target: target)
        applyAndScheduleFocus(focused)
    }

    func handleMouseClick() {
        let now = DispatchTime.now().uptimeNanoseconds
        let wasInSpotlight = state.withLock { s -> Bool in
            s.armedUntil = now &+ Self.armWindowNs
            return s.inSpotlight
        }
        guard wasInSpotlight else { return }
        let focused = isSpotlightFocused(target: 0)
        applyAndScheduleFocus(focused)
    }

    private func startPeriodicCheck() {
        timerLock.withLock { timer in
            guard timer == nil else { return }
            let source = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
            source.schedule(
                deadline: .now() + .nanoseconds(Int(Self.periodicCheckIntervalNs)),
                repeating: .nanoseconds(Int(Self.periodicCheckIntervalNs))
            )
            source.setEventHandler { [weak self] in
                guard let self else { return }
                let stillInSpotlight = self.state.withLock { $0.inSpotlight }
                guard stillInSpotlight else {
                    self.stopPeriodicCheck()
                    return
                }
                let focused = self.isSpotlightFocused(target: 0)
                self.applyAndScheduleFocus(focused)
            }
            source.resume()
            timer = source
        }
    }

    private func stopPeriodicCheck() {
        let source = timerLock.withLock { timer -> DispatchSourceTimer? in
            let current = timer
            timer = nil
            return current
        }
        source?.cancel()
    }

    func setTrusted(_ trusted: Bool) {
        if trusted {
            reloadRunningPIDs()
        } else {
            transitionLock.lock()
            state.withLock {
                $0.spotlightPIDs.removeAll()
                $0.nonSpotlightPIDs.removeAll()
                $0.armedUntil = 0
                $0.inSpotlight = false
            }
            transitionLock.unlock()
            stopPeriodicCheck()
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

    private func isSpotlightFocused(target: Int64) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        let isSpotlightTarget = target > 0 && isSpotlightPID(pid_t(target))
        let shouldProbe = Self.shouldProbeFocusedElement(
            target: target,
            isSpotlightTarget: isSpotlightTarget,
            hasVisibleWindow: {
                let pids = currentSpotlightPIDs()
                return !pids.isEmpty && hasVisibleSpotlightWindow(pids: pids)
            }
        )
        guard shouldProbe else { return false }
        return readFocusedElementPIDIsSpotlight()
    }

    private func readFocusedElementPIDIsSpotlight() -> Bool {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.05)
        var out: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &out) == .success,
              let raw = out, CFGetTypeID(raw) == AXUIElementGetTypeID() else {
            return false
        }
        let element = raw as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.05)
        var focusedPID: pid_t = 0
        guard AXUIElementGetPid(element, &focusedPID) == .success, focusedPID > 0 else {
            return false
        }
        return isSpotlightPID(focusedPID)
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
