import Foundation
import ServiceManagement
@testable import EVKeyKit

private final class MockLoginItemBackend: LoginItemBackend {
    var status: LaunchAtLoginStatus
    var registerOutcome: LaunchAtLoginStatus
    var registerError: Error?
    var registerCalls = 0
    var unregisterCalls = 0

    init(
        status: LaunchAtLoginStatus,
        registerOutcome: LaunchAtLoginStatus = .enabled,
        registerError: Error? = nil
    ) {
        self.status = status
        self.registerOutcome = registerOutcome
        self.registerError = registerError
    }

    func register() throws {
        registerCalls += 1
        status = registerOutcome
        if let registerError {
            throw registerError
        }
    }

    func unregister() throws {
        unregisterCalls += 1
        status = .notRegistered
    }

    func openSystemSettings() {}
}

/// Self-checks for LaunchAgent / SMAppService login-item state mapping, legacy plist validation, migration, and enable/disable round-trips.
func runLaunchAgentChecks() {
    // 1. SMAppService.Status -> LaunchAtLoginStatus mapping.
    check(LaunchAtLoginStatus(.enabled) == .enabled, "SMAppService .enabled maps to .enabled")
    check(LaunchAtLoginStatus(.requiresApproval) == .requiresApproval, "SMAppService .requiresApproval maps to .requiresApproval")
    check(LaunchAtLoginStatus(.notRegistered) == .notRegistered, "SMAppService .notRegistered maps to .notRegistered")
    check(LaunchAtLoginStatus(.notFound) == .notFound, "SMAppService .notFound maps to .notFound")
    check(LaunchAgent.legacyPlistNames.contains("com.chrisnguyen.evkey.plist"), "legacyPlistNames includes upstream com.chrisnguyen.evkey.plist")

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

        let chrisLegacyPlist = tempDir.appendingPathComponent("com.chrisnguyen.evkey.plist")
        try missingData.write(to: chrisLegacyPlist)

        let unrelatedPlist = tempDir.appendingPathComponent("com.example.unrelated.plist")
        try validData.write(to: unrelatedPlist)

        // 3. Enable & disable round-trips with legacy plist & launchd override cleanup.
        let backend = MockLoginItemBackend(status: .notRegistered, registerOutcome: .enabled)
        var launchctlCalls: [[String]] = []

        try LaunchAgent.set(true, backend: backend, launchAgentsDirectory: tempDir, currentXPCServiceName: nil) { args in
            launchctlCalls.append(args)
        }
        check(backend.status == .enabled && backend.registerCalls == 1, "enable registers SMAppService when notRegistered")
        check(!FileManager.default.fileExists(atPath: missingExePlist.path), "enable removes stale bettervikey plist")
        check(!FileManager.default.fileExists(atPath: evkeyLegacyPlist.path), "enable removes stale legacy EVKey plist")
        check(!FileManager.default.fileExists(atPath: chrisLegacyPlist.path), "enable removes stale com.chrisnguyen.evkey plist")
        check(FileManager.default.fileExists(atPath: unrelatedPlist.path), "enable leaves unrelated plists untouched")
        check(launchctlCalls.contains(where: { $0.first == "bootout" && $0.last?.hasSuffix("/\(LaunchAgent.label)") == true }), "bootout called for legacy label")
        check(launchctlCalls.contains(where: { $0.first == "enable" && $0.last?.hasSuffix("/\(LaunchAgent.label)") == true }), "enable clears disabled override for legacy label")

        // Enabling when already enabled is idempotent.
        try LaunchAgent.set(true, backend: backend, launchAgentsDirectory: tempDir, currentXPCServiceName: nil) { _ in }
        check(backend.registerCalls == 1, "enable does not re-register when already enabled")

        // Disable unregisters.
        try LaunchAgent.set(false, backend: backend, launchAgentsDirectory: tempDir, currentXPCServiceName: nil) { _ in }
        check(backend.status == .notRegistered && backend.unregisterCalls == 1, "disable unregisters enabled login item")

        // Disable when already notRegistered does not call unregister.
        try LaunchAgent.set(false, backend: backend, launchAgentsDirectory: tempDir, currentXPCServiceName: nil) { _ in }
        check(backend.unregisterCalls == 1, "disable is a no-op when already notRegistered")

        // 4. register() throwing Operation not permitted while setting status == .requiresApproval.
        let throwingApprovalBackend = MockLoginItemBackend(
            status: .notRegistered,
            registerOutcome: .requiresApproval,
            registerError: NSError(domain: "SMAppServiceErrorDomain", code: 1, userInfo: [NSLocalizedDescriptionKey: "Operation not permitted"])
        )
        try LaunchAgent.set(true, backend: throwingApprovalBackend, launchAgentsDirectory: tempDir, currentXPCServiceName: nil) { _ in }
        check(throwingApprovalBackend.status == .requiresApproval, "enable swallows error when register() sets status == .requiresApproval")

        // Non-requiresApproval error still throws.
        let failingBackend = MockLoginItemBackend(
            status: .notRegistered,
            registerOutcome: .notRegistered,
            registerError: NSError(domain: "SMAppServiceErrorDomain", code: 2)
        )
        var threwNonApproval = false
        do {
            try LaunchAgent.set(true, backend: failingBackend, launchAgentsDirectory: tempDir, currentXPCServiceName: nil) { _ in }
        } catch {
            threwNonApproval = true
        }
        check(threwNonApproval, "enable rethrows error when status is not .requiresApproval")

        // Enable resulting in .requiresApproval can also be disabled cleanly.
        try LaunchAgent.set(false, backend: throwingApprovalBackend, launchAgentsDirectory: tempDir, currentXPCServiceName: nil) { _ in }
        check(throwingApprovalBackend.status == .notRegistered && throwingApprovalBackend.unregisterCalls == 1, "disable unregisters .requiresApproval item")

        // 5. Self-termination guard: skip bootout when currentXPCServiceName == LaunchAgent.label.
        try missingData.write(to: missingExePlist)
        var selfGuardCalls: [[String]] = []
        LaunchAgent.removeLegacyLaunchAgents(
            in: tempDir,
            currentXPCServiceName: LaunchAgent.label
        ) { args in
            selfGuardCalls.append(args)
        }
        check(!FileManager.default.fileExists(atPath: missingExePlist.path), "removeLegacyLaunchAgents removes plist even when running under same label")
        check(!selfGuardCalls.contains(where: { $0.first == "bootout" && $0.last?.hasSuffix("/\(LaunchAgent.label)") == true }), "removeLegacyLaunchAgents skips bootout for currentXPCServiceName")
        check(selfGuardCalls.contains(where: { $0.first == "enable" && $0.last?.hasSuffix("/\(LaunchAgent.label)") == true }), "removeLegacyLaunchAgents still calls enable for label")

        // 6. Startup migration tests.
        // 6a. Does nothing when isAppBundle == false.
        try missingData.write(to: missingExePlist)
        let nonBundleBackend = MockLoginItemBackend(status: .notRegistered, registerOutcome: .enabled)
        LaunchAgent.migrateLegacyIfNeeded(
            backend: nonBundleBackend,
            launchAgentsDirectory: tempDir,
            isAppBundle: false,
            currentXPCServiceName: nil
        ) { _ in }
        check(FileManager.default.fileExists(atPath: missingExePlist.path) && nonBundleBackend.registerCalls == 0, "migration does nothing when isAppBundle == false")

        // 6b. Removes plist and registers when isAppBundle == true.
        let bundleBackend = MockLoginItemBackend(status: .notRegistered, registerOutcome: .enabled)
        LaunchAgent.migrateLegacyIfNeeded(
            backend: bundleBackend,
            launchAgentsDirectory: tempDir,
            isAppBundle: true,
            currentXPCServiceName: nil
        ) { _ in }
        check(!FileManager.default.fileExists(atPath: missingExePlist.path) && bundleBackend.registerCalls == 1 && bundleBackend.status == .enabled, "migration removes legacy plist and registers when isAppBundle == true")

        // 6c. Does nothing when com.mainhatduy.bettervikey.plist is absent.
        let absentBackend = MockLoginItemBackend(status: .notRegistered, registerOutcome: .enabled)
        LaunchAgent.migrateLegacyIfNeeded(
            backend: absentBackend,
            launchAgentsDirectory: tempDir,
            isAppBundle: true,
            currentXPCServiceName: nil
        ) { _ in }
        check(absentBackend.registerCalls == 0, "migration does nothing when legacy plist is absent")

        // 6d. Handles throwing .requiresApproval registration without crashing.
        try missingData.write(to: missingExePlist)
        let throwingMigrateBackend = MockLoginItemBackend(
            status: .notRegistered,
            registerOutcome: .requiresApproval,
            registerError: NSError(domain: "SMAppServiceErrorDomain", code: 1)
        )
        LaunchAgent.migrateLegacyIfNeeded(
            backend: throwingMigrateBackend,
            launchAgentsDirectory: tempDir,
            isAppBundle: true,
            currentXPCServiceName: nil
        ) { _ in }
        check(!FileManager.default.fileExists(atPath: missingExePlist.path) && throwingMigrateBackend.status == .requiresApproval, "migration handles throwing .requiresApproval without crashing")
    } catch {
        check(false, "LaunchAgentChecks threw unexpected error: \(error)")
    }
}
