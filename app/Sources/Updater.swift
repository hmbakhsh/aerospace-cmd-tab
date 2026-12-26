import AppKit

// Every 6 hours: read the latest version from the releases/latest redirect,
// then let update.sh install it the way this copy was installed.

let releasesURL = URL(string: "https://github.com/hmbakhsh/aerospace-cmd-tab/releases/latest")!

func isNewer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }

enum Updater {
    static var available: String?
    /// The Homebrew cask is updated a little after the release appears.
    static var retries = 0

    static func start() {
        guard underLaunchd else { return }
        check()
        Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { _ in check() }
        // Replaced on disk by `brew upgrade` or install.sh: run the new version.
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            let info = NSDictionary(contentsOf: Bundle.main.bundleURL.appendingPathComponent("Contents/Info.plist"))
            if let v = info?["CFBundleShortVersionString"] as? String, v != appVersion, !switcher.active { restart() }
        }
    }

    static func check(manual: Bool = false) {
        var req = URLRequest(url: releasesURL)
        req.httpMethod = "HEAD"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: req) { _, res, _ in
            guard let tag = res?.url?.lastPathComponent, tag.hasPrefix("v") else { return }
            let latest = String(tag.dropFirst())
            DispatchQueue.main.async {
                available = isNewer(latest, than: appVersion) ? latest : nil
                if available != nil, manual || Settings.autoUpdate { install() }
            }
        }.resume()
    }

    /// The script restarts us when the new version is in place.
    static func install() {
        guard !switcher.active else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) { install() }
            return
        }
        guard let script = Bundle.main.path(forResource: "update", ofType: "sh") else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [script, Bundle.main.bundlePath]
        if let h = FileHandle(forWritingAtPath: logPath) { h.seekToEndOfFile(); p.standardOutput = h; p.standardError = h }
        p.terminationHandler = { _ in
            // Still here, so nothing was installed.
            DispatchQueue.main.async {
                guard retries < 3 else { retries = 0; return }
                retries += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 600) { check() }
            }
        }
        do { try p.run() } catch { log("update failed to start: \(error)") }
    }
}
