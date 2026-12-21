import Foundation
import ServiceManagement

/// macOS login-item status mapped from `SMAppService.Status` so callers and tests do not depend on `ServiceManagement` directly.
public enum LaunchAtLoginStatus: Equatable {
    case enabled
    case requiresApproval
    case notRegistered
    case notFound

    init(_ status: SMAppService.Status) {
        switch status {
        case .enabled:
            self = .enabled
        case .requiresApproval:
            self = .requiresApproval
        case .notRegistered:
            self = .notRegistered
        case .notFound:
            self = .notFound
        @unknown default:
            self = .notFound
        }
    }
}

protocol LoginItemBackend {
    var status: LaunchAtLoginStatus { get }
    func register() throws
    func unregister() throws
    func openSystemSettings()
}

private struct SMAppServiceBackend: LoginItemBackend {
    var status: LaunchAtLoginStatus {
        LaunchAtLoginStatus(SMAppService.mainApp.status)
    }

    func register() throws {
        try SMAppService.mainApp.register()
    }

    func unregister() throws {
        try SMAppService.mainApp.unregister()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

/// Manages "Start at login" via `SMAppService.mainApp` (macOS 13+).
///
/// Why `SMAppService.mainApp` instead of `~/Library/LaunchAgents/*.plist`:
/// - A user LaunchAgent plist hardcodes `ProgramArguments[0]` to the binary path active when toggled on;
///   if toggled from a build/worktree path or moved later, `launchd` fails at login with exit code 78 (`EX_CONFIG`).
/// - `SMAppService.mainApp` registers the app bundle (`com.mainhatduy.bettervikey`) with Background Task Management,
///   survives in-place rebuilds of `/Applications/Better-ViKey.app`, appears under "Open at Login" in System Settings,
///   and surfaces `.requiresApproval` when macOS BTM requires user confirmation on ad-hoc signed builds.
enum LaunchAgent {
    static let label = ForegroundWatcher.ownBundleID

    /// Legacy LaunchAgent labels that may exist from earlier Better-ViKey or upstream EVKey builds.
    static let legacyPlistNames = [
        "\(ForegroundWatcher.ownBundleID).plist",
        "com.chrisnguyen.evkey.plist",
        "com.evkey.EVKey.plist",
        "com.lamquangminh.evkey.plist",
    ]

    static var defaultLaunchAgentsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents", isDirectory: true)
    }

    static var plistURL: URL {
        defaultLaunchAgentsDirectory.appendingPathComponent("\(label).plist")
    }

    static var status: LaunchAtLoginStatus {
        SMAppServiceBackend().status
    }

    static var isInstalled: Bool {
        status == .enabled
    }

    static var requiresApproval: Bool {
        status == .requiresApproval
    }

    static func openLoginItemsSettings() {
        SMAppServiceBackend().openSystemSettings()
    }

    static func migrateLegacyIfNeeded() {
        migrateLegacyIfNeeded(
            backend: SMAppServiceBackend(),
            launchAgentsDirectory: defaultLaunchAgentsDirectory,
            isAppBundle: Bundle.main.bundleURL.pathExtension == "app",
            currentXPCServiceName: ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"],
            runLaunchctl: runLaunchctlCommand
        )
    }

    static func migrateLegacyIfNeeded(
        backend: LoginItemBackend,
        launchAgentsDirectory: URL,
        isAppBundle: Bool = Bundle.main.bundleURL.pathExtension == "app",
        currentXPCServiceName: String? = ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"],
        fileManager: FileManager = .default,
        runLaunchctl: ([String]) -> Void
    ) {
        guard isAppBundle else { return }
        let legacyURL = launchAgentsDirectory.appendingPathComponent("\(label).plist")
        guard fileManager.fileExists(atPath: legacyURL.path) else { return }

        removeLegacyLaunchAgents(
            in: launchAgentsDirectory,
            currentXPCServiceName: currentXPCServiceName,
            fileManager: fileManager,
            runLaunchctl: runLaunchctl
        )
        let current = backend.status
        if current == .notRegistered || current == .notFound {
            try? backend.register()
        }
    }

    static func set(_ on: Bool) throws {
        try set(
            on,
            backend: SMAppServiceBackend(),
            launchAgentsDirectory: defaultLaunchAgentsDirectory,
            currentXPCServiceName: ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"],
            runLaunchctl: runLaunchctlCommand
        )
    }

    static func set(
        _ on: Bool,
        backend: LoginItemBackend,
        launchAgentsDirectory: URL,
        currentXPCServiceName: String? = ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"],
        runLaunchctl: ([String]) -> Void
    ) throws {
        // Always clean up legacy LaunchAgent plists and disabled overrides so launchd never runs a stale binary
        // or races SMAppService.mainApp with a duplicate instance at login.
        removeLegacyLaunchAgents(
            in: launchAgentsDirectory,
            currentXPCServiceName: currentXPCServiceName,
            runLaunchctl: runLaunchctl
        )

        if on {
            if backend.status != .enabled {
                do {
                    try backend.register()
                } catch {
                    if backend.status != .requiresApproval {
                        throw error
                    }
                }
            }
        } else {
            let current = backend.status
            if current == .enabled || current == .requiresApproval {
                try backend.unregister()
            }
        }
    }

    /// Returns `true` only if a legacy plist exists, parses as a dictionary, and its executable path exists on disk.
    static func isLegacyPlistValid(at url: URL, fileManager: FileManager = .default) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let args = dict["ProgramArguments"] as? [String],
              let executable = args.first, !executable.isEmpty
        else {
            return false
        }
        return fileManager.isExecutableFile(atPath: executable)
    }

    /// Removes any legacy LaunchAgent plists in `directory` and clears launchd state/disabled overrides for their labels.
    @discardableResult
    static func removeLegacyLaunchAgents(
        in directory: URL,
        currentXPCServiceName: String? = ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"],
        fileManager: FileManager = .default,
        runLaunchctl: ([String]) -> Void
    ) -> [URL] {
        var removed: [URL] = []
        let domain = "gui/\(getuid())"

        for name in legacyPlistNames {
            let url = directory.appendingPathComponent(name)
            guard fileManager.fileExists(atPath: url.path) else { continue }
            let plistLabel = (name as NSString).deletingPathExtension
            try? fileManager.removeItem(at: url)
            if currentXPCServiceName != plistLabel {
                runLaunchctl(["bootout", "\(domain)/\(plistLabel)"])
            }
            runLaunchctl(["enable", "\(domain)/\(plistLabel)"])
            removed.append(url)
        }
        return removed
    }

    private static func runLaunchctlCommand(_ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
        process.waitUntilExit()
    }
}
