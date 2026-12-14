import Foundation

/// Metadata for the active, non-private Ardia tab. URLs from Ardia's default CLI output
/// omit query strings and fragments, avoiding search terms and tokens.
public struct ArdiaTabMetadata: Equatable, Sendable {
    public let tabID: String
    public let windowID: String
    public let profileID: String?
    public let title: String?
    public let url: String?
    public let groupPath: String?
    public let section: String

    public init(tabID: String, windowID: String, profileID: String?, title: String?, url: String?,
                groupPath: String?, section: String) {
        self.tabID = tabID
        self.windowID = windowID
        self.profileID = profileID
        self.title = title
        self.url = url
        self.groupPath = groupPath
        self.section = section
    }
}

/// Reads Ardia's supported CLI snapshot. Parsing is separate so the nested workspace
/// hierarchy can be tested without Ardia or a running browser.
enum ArdiaTabSnapshotParser {
    private static let sections: [(label: String, key: String)] = [
        ("Top Apps", "topApps"),
        ("Pinned", "pinned"),
        ("Tabs", "tabs"),
    ]

    static func activeTab(from data: Data) -> ArdiaTabMetadata? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let windows = root["windows"] as? [[String: Any]],
              let focused = windows.first(where: { $0["focused"] as? Bool == true }),
              let windowID = focused["id"] as? String,
              let spaces = focused["spaces"] as? [[String: Any]] else { return nil }

        // The shown profile is the one visible in this window. Keep other spaces as a
        // fallback for CLI versions that omit the shown marker.
        let orderedSpaces = spaces.enumerated().sorted {
            let lhs = $0.element["shown"] as? Bool ?? false
            let rhs = $1.element["shown"] as? Bool ?? false
            return lhs == rhs ? $0.offset < $1.offset : lhs && !rhs
        }.map { $0.element }

        for space in orderedSpaces {
            let profileID = space["profile"] as? String
            for section in sections {
                guard let items = space[section.key] as? [[String: Any]],
                      let found = findActiveTab(items, path: [], depth: 0) else { continue }
                return ArdiaTabMetadata(
                    tabID: found.tabID,
                    windowID: windowID,
                    profileID: profileID,
                    title: found.title,
                    url: found.url,
                    groupPath: found.path.isEmpty ? nil : found.path.joined(separator: " / "),
                    section: section.label
                )
            }
        }
        return nil
    }

    private struct FoundTab {
        let tabID: String
        let title: String?
        let url: String?
        let path: [String]
    }

    private static func findActiveTab(_ items: [[String: Any]], path: [String], depth: Int) -> FoundTab? {
        guard depth < 32 else { return nil }
        for item in items {
            switch item["type"] as? String {
            case "tab":
                guard item["active"] as? Bool == true, let id = item["id"] as? String else { continue }
                return FoundTab(tabID: id, title: item["title"] as? String, url: item["url"] as? String, path: path)
            case "group":
                let label = (item["label"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                    ?? (item["id"] as? String)
                if let children = item["items"] as? [[String: Any]],
                   let found = findActiveTab(children, path: label.map { path + [$0] } ?? path, depth: depth + 1) {
                    return found
                }
            case "folder":
                let label = (item["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                    ?? (item["id"] as? String)
                if let children = item["items"] as? [[String: Any]],
                   let found = findActiveTab(children, path: label.map { path + [$0] } ?? path, depth: depth + 1) {
                    return found
                }
            default:
                continue
            }
        }
        return nil
    }
}

public struct ArdiaBrowserProvider: Sendable {
    public init() {}

    public static func isArdia(bundleID: String, appName: String) -> Bool {
        bundleID.localizedCaseInsensitiveContains("ardia")
            || appName.caseInsensitiveCompare("Ardia") == .orderedSame
    }

    public static var isCLIInstalled: Bool { executableURL() != nil }

    public func activeTab() async -> ArdiaTabMetadata? {
        guard let data = await Self.run(["tabs", "--json"]) else { return nil }
        return ArdiaTabSnapshotParser.activeTab(from: data)
    }

    static func executableURL() -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var candidates = [
            home.appendingPathComponent(".local/bin/ardia"),
            URL(fileURLWithPath: "/opt/homebrew/bin/ardia"),
            URL(fileURLWithPath: "/usr/local/bin/ardia"),
        ]
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        candidates.append(contentsOf: path.split(separator: ":").map {
            URL(fileURLWithPath: String($0), isDirectory: true).appendingPathComponent("ardia")
        })
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private static func run(_ arguments: [String], timeout: TimeInterval = 3) async -> Data? {
        guard let executable = executableURL() else { return nil }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                let pipe = Pipe()
                process.executableURL = executable
                process.arguments = arguments
                process.standardInput = FileHandle.nullDevice
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice
                do {
                    try process.run()
                } catch {
                    continuation.resume(returning: nil)
                    return
                }

                let timeoutWork = DispatchWorkItem {
                    if process.isRunning { process.terminate() }
                }
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout, execute: timeoutWork)

                // Drain stdout while the process is running; otherwise a large workspace
                // snapshot could fill the pipe and deadlock before process termination.
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                timeoutWork.cancel()
                guard process.terminationStatus == 0, data.count <= 8_000_000 else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: data)
            }
        }
    }
}
