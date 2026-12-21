import Foundation
import ServiceManagement
@testable import EVKeyKit

private final class MockLoginItemBackend: LoginItemBackend {
    var status: LaunchAtLoginStatus
    var registerOutcome: LaunchAtLoginStatus
    var registerCalls = 0
    var unregisterCalls = 0

    init(status: LaunchAtLoginStatus, registerOutcome: LaunchAtLoginStatus = .enabled) {
        self.status = status
        self.registerOutcome = registerOutcome
    }

    func register() throws {
        registerCalls += 1
        status = registerOutcome
    }

    func unregister() throws {
        unregisterCalls += 1
        status = .notRegistered
    }

    func openSystemSettings() {}
}

/// Self-checks for LaunchAgent / SMAppService login-item state mapping, legacy plist validation, and enable/disable round-trips.
func runLaunchAgentChecks() {
    // 1. SMAppService.Status -> LaunchAtLoginStatus mapping.
    check(LaunchAtLoginStatus(.enabled) == .enabled, "SMAppService .enabled maps to .enabled")
    check(LaunchAtLoginStatus(.requiresApproval) == .requiresApproval, "SMAppService .requiresApproval maps to .requiresApproval")
    check(LaunchAtLoginStatus(.notRegistered) == .notRegistered, "SMAppService .notRegistered maps to .notRegistered")
    check(LaunchAtLoginStatus(.notFound) == .notFound, "SMAppService .notFound maps to .notFound")

    // Bilingual approval prompt exists and differs between Vietnamese and English.
    let previousLang = UIStrings.language
    defer { UIStrings.language = previousLang }
    UIStrings.language = .vi
    let viApproval = UIStrings.tr("system.launchAtLogin.requiresApproval")
    UIStrings.language = .en
    let enApproval = UIStrings.tr("system.launchAtLogin.requiresApproval")
    check(!viApproval.isEmpty && !enApproval.isEmpty && viApproval != enApproval, "requiresApproval UI string is localized in vi and en")

    // 2. Legacy plist validation in a temporary directory.
    let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("evkit-launch-agent-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    do {
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let missingExePlist = tempDir.appendingPathComponent("com.mainhatduy.bettervikey.plist")
        let missingDict: [String: Any] = [
            "Label": LaunchAgent.label,
            "ProgramArguments": ["/nonexistent/worktree/build/Better-ViKey.app/Contents/MacOS/Better-ViKey", "--hidden"],
            "RunAtLoad": true,
        ]
        let missingData = try PropertyListSerialization.data(fromPropertyList: missingDict, format: .xml, options: 0)
        try missingData.write(to: missingExePlist)
        check(!LaunchAgent.isLegacyPlistValid(at: missingExePlist), "plist pointing to missing executable is invalid")

        let fakeExe = tempDir.appendingPathComponent("Better-ViKey")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: fakeExe)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fakeExe.path)

        let validExePlist = tempDir.appendingPathComponent("valid.plist")
        let validDict: [String: Any] = [
            "Label": LaunchAgent.label,
            "ProgramArguments": [fakeExe.path],
            "RunAtLoad": true,
        ]
        let validData = try PropertyListSerialization.data(fromPropertyList: validDict, format: .xml, options: 0)
        try validData.write(to: validExePlist)
        check(LaunchAgent.isLegacyPlistValid(at: validExePlist), "plist pointing to existing executable is valid")

        let evkeyLegacyPlist = tempDir.appendingPathComponent("com.evkey.EVKey.plist")
        try missingData.write(to: evkeyLegacyPlist)

        let unrelatedPlist = tempDir.appendingPathComponent("com.example.unrelated.plist")
        try validData.write(to: unrelatedPlist)

        // 3. Enable & disable round-trips with legacy plist & launchd override cleanup.
        let backend = MockLoginItemBackend(status: .notRegistered, registerOutcome: .enabled)
        var launchctlCalls: [[String]] = []

        try LaunchAgent.set(true, backend: backend, launchAgentsDirectory: tempDir) { args in
            launchctlCalls.append(args)
        }
        check(backend.status == .enabled && backend.registerCalls == 1, "enable registers SMAppService when notRegistered")
        check(!FileManager.default.fileExists(atPath: missingExePlist.path), "enable removes stale bettervikey plist")
        check(!FileManager.default.fileExists(atPath: evkeyLegacyPlist.path), "enable removes stale legacy EVKey plist")
        check(FileManager.default.fileExists(atPath: unrelatedPlist.path), "enable leaves unrelated plists untouched")
        check(launchctlCalls.contains(where: { $0.first == "bootout" && $0.last?.hasSuffix("/\(LaunchAgent.label)") == true }), "bootout called for legacy label")
        check(launchctlCalls.contains(where: { $0.first == "enable" && $0.last?.hasSuffix("/\(LaunchAgent.label)") == true }), "enable clears disabled override for legacy label")

        // Enabling when already enabled is idempotent.
        try LaunchAgent.set(true, backend: backend, launchAgentsDirectory: tempDir) { _ in }
        check(backend.registerCalls == 1, "enable does not re-register when already enabled")

        // Disable unregisters.
        try LaunchAgent.set(false, backend: backend, launchAgentsDirectory: tempDir) { _ in }
        check(backend.status == .notRegistered && backend.unregisterCalls == 1, "disable unregisters enabled login item")

        // Disable when already notRegistered does not call unregister.
        try LaunchAgent.set(false, backend: backend, launchAgentsDirectory: tempDir) { _ in }
        check(backend.unregisterCalls == 1, "disable is a no-op when already notRegistered")

        // Enable resulting in .requiresApproval can also be disabled cleanly.
        let approvalBackend = MockLoginItemBackend(status: .notRegistered, registerOutcome: .requiresApproval)
        try LaunchAgent.set(true, backend: approvalBackend, launchAgentsDirectory: tempDir) { _ in }
        check(approvalBackend.status == .requiresApproval, "enable preserves .requiresApproval status")
        try LaunchAgent.set(false, backend: approvalBackend, launchAgentsDirectory: tempDir) { _ in }
        check(approvalBackend.status == .notRegistered && approvalBackend.unregisterCalls == 1, "disable unregisters .requiresApproval item")
    } catch {
        check(false, "LaunchAgentChecks threw unexpected error: \(error)")
    }
}
