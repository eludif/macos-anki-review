import AppKit

/// Starts Anki Desktop hidden in the background, the macOS counterpart of the
/// Omarchy widget's hidden `special:anki-review` workspace.
@MainActor
public enum AnkiLauncher {
    public static let bundleID = "net.ankiweb.anki"
    static let ankiConnectID = "2055492159"
    private static var pending = false

    /// Refines an unreachable error: if Anki's add-on folder exists without AnkiConnect, say so.
    public static func diagnose(_ error: ReviewError) -> ReviewError {
        guard error.isUnreachable else { return error }
        let addons = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/Anki2/addons21")
        var isDir: ObjCBool = false
        let fm = FileManager.default
        if fm.fileExists(atPath: addons.path, isDirectory: &isDir), isDir.boolValue,
           !fm.fileExists(atPath: addons.appending(path: ankiConnectID).path) {
            return .addonMissing
        }
        return .connection
    }

    /// Reuses a connected Anki session, otherwise launches Anki hidden and waits for the deck list.
    public static func launch(using anki: AnkiConnect) async throws(ReviewError) -> [String] {
        guard !pending else { throw .launchPending }
        pending = true
        defer { pending = false }

        do {
            return try await anki.decks()
        } catch .refused {
            // Nothing is listening yet; fall through and start Anki.
        }

        if diagnose(.refused) == .addonMissing { throw .addonMissing }
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            throw .ankiMissing
        }
        guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty else {
            throw .ankiRunning
        }

        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.hides = true
        config.addsToRecentItems = false
        do {
            _ = try await NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        } catch {
            throw .launchFailed
        }

        let deadline = Date.now.addingTimeInterval(15)
        while Date.now < deadline {
            do {
                return try await anki.decks()
            } catch where error.isUnreachable {
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
        throw .launchTimeout
    }
}
