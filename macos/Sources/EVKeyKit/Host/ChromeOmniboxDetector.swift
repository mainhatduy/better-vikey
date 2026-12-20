import AppKit
import ApplicationServices
import os

/// Only the main run loop manages the observer. The tap reads a cached decision and never calls AX.
final class ChromeOmniboxDetector {
    static let chromeID = "com.google.Chrome"

    struct Field {
        var role: String
        var subrole: String?
        var identifier: String?
        var title: String?
        var description: String?
        var ancestors: [String]

        var isOmnibox: Bool {
            guard role == kAXTextFieldRole, subrole != kAXSecureTextFieldSubrole,
                  ancestors.contains(kAXToolbarRole), ancestors.last == kAXWindowRole,
                  !ancestors.contains("AXWebArea") else { return false }
            if identifier == "kOmniboxElementId" { return true }
            let labels = ["Address and search bar", "Thanh địa chỉ và tìm kiếm"]
            return labels.contains(title ?? "") || labels.contains(description ?? "")
        }
    }

    // Drop late replies, including those from a previous window in the same process.
    struct Cache {
        private(set) var revision = 0
        private var chromePID: pid_t?
        private var matched = false

        mutating func reset(bundleID: String?, pid: pid_t) {
            chromePID = bundleID == ChromeOmniboxDetector.chromeID && pid > 0 ? pid : nil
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
            guard matched, let chromePID else { return false }
            // A session tap may run before the system assigns a destination PID.
            return target <= 0 || target == Int64(chromePID)
        }
    }

    private let cache = OSAllocatedUnfairLock(initialState: Cache())
    private let queue = DispatchQueue(label: "Better-ViKey.chrome-focus", qos: .userInitiated)
    private var observer: AXObserver?
    private var pid: pid_t = 0

    func matches(target: Int64) -> Bool {
        cache.withLock { $0.matches(target: target) }
    }

    func activate(_ app: NSRunningApplication?) {
        let id = app?.bundleIdentifier
        pid = app?.processIdentifier ?? 0
        cache.withLock { $0.reset(bundleID: id, pid: pid) }
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
            self.observer = nil
        }
        guard id == Self.chromeID, pid > 0, AXIsProcessTrusted() else { return }
        let application = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(application, 0.05)
        var created: AXObserver?
        let result = AXObserverCreate(pid, { observer, _, _, context in
            guard let context else { return }
            let detector = Unmanaged<ChromeOmniboxDetector>.fromOpaque(context).takeUnretainedValue()
            if detector.observer === observer { detector.refresh() }
        }, &created)
        guard result == .success, let created else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        for name in [kAXFocusedUIElementChangedNotification, kAXFocusedWindowChangedNotification] {
            guard AXObserverAddNotification(created, application, name as CFString, context) == .success else { return }
        }
        observer = created
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        refresh()
    }

    private func refresh() {
        let request = cache.withLock {
            $0.invalidate()
            return $0.revision
        }
        queue.async { [weak self, pid] in
            guard let self, self.cache.withLock({ $0.revision }) == request else { return }
            let match = Self.readFocus(pid)?.isOmnibox == true
            self.cache.withLock { $0.complete(request, matched: match) }
        }
    }

    // Read structural metadata only. Never request AXValue or the contents of a selection.
    private static func readFocus(_ pid: pid_t) -> Field? {
        func attribute(_ node: AXUIElement, _ name: String) -> CFTypeRef? {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(node, name as CFString, &value) == .success else { return nil }
            return value
        }
        func element(_ node: AXUIElement, _ name: String) -> AXUIElement? {
            guard let raw = attribute(node, name), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return nil }
            let result = raw as! AXUIElement
            AXUIElementSetMessagingTimeout(result, 0.05)
            return result
        }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.05)
        guard let focus = element(app, kAXFocusedUIElementAttribute),
              let role = attribute(focus, kAXRoleAttribute) as? String, role == kAXTextFieldRole else { return nil }
        let subrole = attribute(focus, kAXSubroleAttribute) as? String
        guard subrole != kAXSecureTextFieldSubrole else { return nil }
        var ancestors: [String] = []
        var node = focus
        for _ in 0..<16 {
            guard let parent = element(node, kAXParentAttribute),
                  let role = attribute(parent, kAXRoleAttribute) as? String, role != "AXWebArea" else { return nil }
            ancestors.append(role)
            if role == kAXWindowRole { break }
            node = parent
        }
        guard ancestors.contains(kAXToolbarRole) else { return nil }
        return Field(role: role, subrole: subrole, identifier: attribute(focus, kAXIdentifierAttribute) as? String,
                     title: attribute(focus, kAXTitleAttribute) as? String,
                     description: attribute(focus, kAXDescriptionAttribute) as? String, ancestors: ancestors)
    }
}
