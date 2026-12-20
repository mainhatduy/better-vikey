import AppKit
import ApplicationServices
import os

/// Tracks whether macOS Spotlight (`com.apple.Spotlight`) currently owns keyboard focus.
/// Spotlight is an `LSUIElement` non-activating panel, so `NSWorkspace` activation notifications
/// and `frontmostApplication` never report it. Only the main run loop manages the observer; the
/// event tap reads the lock-protected cache and never calls AX.
final class SpotlightDetector {
    static let spotlightID = "com.apple.Spotlight"

    struct Cache {
        private(set) var revision = 0
        private var spotlightPID: pid_t?
        private var matched = false

        mutating func setPID(_ pid: pid_t?) {
            spotlightPID = (pid ?? 0) > 0 ? pid : nil
            invalidate()
        }

        mutating func invalidate() {
            matched = false
            revision &+= 1
        }

        mutating func complete(_ request: Int, matched: Bool) {
            if request == revision { self.matched = matched }
        }

        func matches(target: Int64) -> Bool {
            guard let spotlightPID else { return false }
            if target > 0 { return target == Int64(spotlightPID) }
            return matched
        }
    }

    private let cache = OSAllocatedUnfairLock(initialState: Cache())
    private let queue = DispatchQueue(label: "Better-ViKey.spotlight-focus", qos: .userInitiated)
    private var observer: AXObserver?
    private var pid: pid_t = 0
    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var activateObserver: NSObjectProtocol?

    func matches(target: Int64) -> Bool {
        cache.withLock { $0.matches(target: target) }
    }

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        launchObserver = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.bundleIdentifier == Self.spotlightID { self?.attach(app) }
        }
        terminateObserver = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.bundleIdentifier == Self.spotlightID { self?.attach(nil) }
        }
        activateObserver = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refresh()
        }
        attach(NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotlightID).first)
    }

    func setTrusted(_ trusted: Bool) {
        if trusted {
            attach(NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotlightID).first)
        } else {
            attach(nil)
        }
    }

    func refresh() {
        let currentPID = pid
        guard currentPID > 0, AXIsProcessTrusted() else { return }
        let request = cache.withLock {
            $0.invalidate()
            return $0.revision
        }
        queue.async { [weak self] in
            guard let self, self.cache.withLock({ $0.revision }) == request else { return }
            let match = Self.focusedPID() == currentPID
            self.cache.withLock { $0.complete(request, matched: match) }
        }
    }

    private func attach(_ app: NSRunningApplication?) {
        let nextPID = app?.processIdentifier ?? 0
        pid = nextPID
        cache.withLock { $0.setPID(nextPID > 0 ? nextPID : nil) }
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
            self.observer = nil
        }
        guard nextPID > 0, AXIsProcessTrusted() else { return }
        let application = AXUIElementCreateApplication(nextPID)
        AXUIElementSetMessagingTimeout(application, 0.05)
        var created: AXObserver?
        let result = AXObserverCreate(nextPID, { observer, _, _, context in
            guard let context else { return }
            let detector = Unmanaged<SpotlightDetector>.fromOpaque(context).takeUnretainedValue()
            if detector.observer === observer { detector.refresh() }
        }, &created)
        guard result == .success, let created else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        let notifications = [
            kAXFocusedUIElementChangedNotification,
            kAXFocusedWindowChangedNotification,
            kAXWindowCreatedNotification,
            kAXUIElementDestroyedNotification,
        ]
        for name in notifications {
            _ = AXObserverAddNotification(created, application, name as CFString, context)
        }
        observer = created
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        refresh()
    }

    private static func focusedPID() -> pid_t? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.05)
        var out: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &out) == .success,
              let raw = out, CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
        var focusedPID: pid_t = 0
        guard AXUIElementGetPid(raw as! AXUIElement, &focusedPID) == .success, focusedPID > 0 else { return nil }
        return focusedPID
    }
}
