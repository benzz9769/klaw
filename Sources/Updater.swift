import Cocoa

/// Checks GitHub Releases for benzz9769/klaw and installs a newer Klaw.app.zip.
final class AppUpdater {
    static let shared = AppUpdater()

    static let owner = "benzz9769"
    static let repo = "klaw"
    static let assetName = "Klaw.app.zip"

    enum Phase: String {
        case idle, checking, upToDate, available, downloading, installing, failed
    }

    private(set) var phase: Phase = .idle
    private(set) var message: String = ""
    private(set) var latestVersion: String = ""
    private(set) var downloadURL: URL?
    var onChange: (() -> Void)?

    var currentVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0"
    }

    func check(userInitiated: Bool) {
        if phase == .checking || phase == .downloading || phase == .installing { return }
        set(.checking, userInitiated ? "กำลังตรวจหาอัปเดต…" : "กำลังตรวจหาอัปเดต…")
        let url = URL(string: "https://api.github.com/repos/\(Self.owner)/\(Self.repo)/releases/latest")!
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("Klaw/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                self?.handleCheck(data: data, response: response, error: error, userInitiated: userInitiated)
            }
        }.resume()
    }

    func installAvailableUpdate() {
        guard let downloadURL else {
            set(.failed, "ยังไม่มีไฟล์อัปเดตให้ติดตั้ง กดตรวจหาอัปเดตก่อน")
            return
        }
        set(.downloading, "กำลังดาวน์โหลด Klaw \(latestVersion)…")
        var request = URLRequest(url: downloadURL, timeoutInterval: 120)
        request.setValue("Klaw/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.downloadTask(with: request) { [weak self] temp, response, error in
            DispatchQueue.main.async {
                self?.handleDownload(temp: temp, response: response, error: error)
            }
        }.resume()
    }

    func openReleasePage() {
        let version = latestVersion.isEmpty ? "" : "/tag/v\(latestVersion)"
        let path = latestVersion.isEmpty ? "/releases/latest" : "/releases\(version)"
        if let url = URL(string: "https://github.com/\(Self.owner)/\(Self.repo)\(path)") {
            NSWorkspace.shared.open(url)
        }
    }

    private func handleCheck(data: Data?, response: URLResponse?, error: Error?, userInitiated: Bool) {
        if let error {
            set(.failed, "ตรวจหาอัปเดตไม่สำเร็จ: \(error.localizedDescription)")
            return
        }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 403 {
            set(.failed, "GitHub จำกัดการเรียกชั่วคราว ลองใหม่ภายหลัง")
            return
        }
        if code == 404 {
            set(.failed, "ไม่พบรีลีสของ benzz9769/klaw")
            return
        }
        guard code == 200, let data else {
            set(.failed, "GitHub ตอบกลับรหัส \(code)")
            return
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            set(.failed, "อ่านข้อมูลรีลีสจาก GitHub ไม่ได้")
            return
        }
        let tag = (json["tag_name"] as? String) ?? ""
        let remote = Self.normalize(tag)
        latestVersion = remote
        downloadURL = Self.assetURL(in: json)
        if remote.isEmpty {
            set(.failed, "รีลีสล่าสุดไม่มีหมายเลขเวอร์ชัน")
            return
        }
        if Self.compare(remote, currentVersion) <= 0 {
            set(.upToDate, "ใช้เวอร์ชันล่าสุดอยู่แล้ว (\(currentVersion))")
            return
        }
        if downloadURL == nil {
            set(.failed, "พบเวอร์ชัน \(remote) แต่รีลีสไม่มีไฟล์ \(Self.assetName)")
            return
        }
        set(.available, "มีเวอร์ชันใหม่ \(remote) พร้อมติดตั้ง")
        if !userInitiated {
            // Keep the status visible; the Settings button performs the install.
        }
    }

    private func handleDownload(temp: URL?, response: URLResponse?, error: Error?) {
        if let error {
            set(.failed, "ดาวน์โหลดไม่สำเร็จ: \(error.localizedDescription)")
            return
        }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (code == 200 || code == 0), let temp else {
            set(.failed, "ดาวน์โหลดไม่สำเร็จ (รหัส \(code))")
            return
        }
        set(.installing, "กำลังติดตั้งและจะเปิดใหม่…")
        do {
            try install(zipAt: temp)
        } catch {
            set(.failed, "ติดตั้งไม่สำเร็จ: \(error.localizedDescription)")
            openReleasePage()
        }
    }

    private func install(zipAt downloaded: URL) throws {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("klaw-update-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        let zip = work.appendingPathComponent(Self.assetName)
        if fm.fileExists(atPath: zip.path) { try fm.removeItem(at: zip) }
        try fm.copyItem(at: downloaded, to: zip)

        let unzip = work.appendingPathComponent("unzipped", isDirectory: true)
        try fm.createDirectory(at: unzip, withIntermediateDirectories: true)
        try run("/usr/bin/ditto", ["-x", "-k", zip.path, unzip.path])

        guard let newApp = findApp(in: unzip) else {
            throw updaterError("ในไฟล์ zip ไม่พบ Klaw.app")
        }
        let newVersion = bundleVersion(at: newApp) ?? latestVersion
        if Self.compare(newVersion, currentVersion) <= 0 {
            throw updaterError("ไฟล์ที่ดาวน์โหลดไม่ใช่เวอร์ชันใหม่กว่า")
        }

        let destination = Bundle.main.bundleURL
        guard destination.pathExtension == "app" else {
            throw updaterError("ต้องเปิดจาก Klaw.app จึงจะอัปเดตทับได้")
        }
        let parent = destination.deletingLastPathComponent()
        guard fm.isWritableFile(atPath: parent.path) else {
            NSWorkspace.shared.activateFileViewerSelecting([zip])
            throw updaterError("ไม่มีสิทธิ์เขียนทับแอปในโฟลเดอร์นี้ ดาวน์โหลดไว้แล้ว ให้ลากทับเอง")
        }

        let staged = work.appendingPathComponent("Klaw.app")
        if fm.fileExists(atPath: staged.path) { try fm.removeItem(at: staged) }
        try fm.copyItem(at: newApp, to: staged)
        try? run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", staged.path])

        let script = work.appendingPathComponent("relaunch.sh")
        let pid = ProcessInfo.processInfo.processIdentifier
        let body = """
        #!/bin/bash
        set -euo pipefail
        PID=\(pid)
        SRC=\(shellQuote(staged.path))
        DEST=\(shellQuote(destination.path))
        i=0
        while kill -0 "$PID" 2>/dev/null; do
          i=$((i + 1))
          if [ "$i" -ge 80 ]; then break; fi
          sleep 0.15
        done
        rm -rf "$DEST"
        /usr/bin/ditto "$SRC" "$DEST"
        /usr/bin/xattr -dr com.apple.quarantine "$DEST" || true
        /usr/bin/open "$DEST"
        """
        try body.write(to: script, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        NSApp.terminate(nil)
    }

    private func findApp(in folder: URL) -> URL? {
        let fm = FileManager.default
        let direct = folder.appendingPathComponent("Klaw.app")
        if fm.fileExists(atPath: direct.path) { return direct }
        guard let items = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return nil }
        if let app = items.first(where: { $0.pathExtension == "app" }) { return app }
        for item in items where item.hasDirectoryPath {
            let nested = item.appendingPathComponent("Klaw.app")
            if fm.fileExists(atPath: nested.path) { return nested }
        }
        return nil
    }

    private func bundleVersion(at app: URL) -> String? {
        let plist = app.appendingPathComponent("Contents/Info.plist")
        guard let dict = NSDictionary(contentsOf: plist) else { return nil }
        return dict["CFBundleShortVersionString"] as? String
    }

    private func run(_ launchPath: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        let err = Pipe()
        process.standardError = err
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            let data = err.fileHandleForReading.readDataToEndOfFile()
            let text = String(data: data, encoding: .utf8) ?? ""
            throw updaterError(text.isEmpty ? "\(launchPath) ล้มเหลว" : text)
        }
    }

    private func set(_ phase: Phase, _ message: String) {
        self.phase = phase
        self.message = message
        onChange?()
    }

    private func updaterError(_ message: String) -> NSError {
        NSError(domain: "app.klaw.update", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func assetURL(in json: [String: Any]) -> URL? {
        guard let assets = json["assets"] as? [[String: Any]] else { return nil }
        let preferred = assets.first { ($0["name"] as? String) == assetName }
        let fallback = assets.first { (($0["name"] as? String) ?? "").lowercased().hasSuffix(".zip") }
        let chosen = preferred ?? fallback
        guard let raw = chosen?["browser_download_url"] as? String else { return nil }
        return URL(string: raw)
    }

    static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("v") { s.removeFirst() }
        return s
    }

    /// Returns 1 if a > b, -1 if a < b, 0 if equal. Non-numeric suffixes are ignored.
    static func compare(_ a: String, _ b: String) -> Int {
        let pa = parts(a)
        let pb = parts(b)
        let n = max(pa.count, pb.count)
        for i in 0..<n {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x > y ? 1 : -1 }
        }
        return 0
    }

    private static func parts(_ version: String) -> [Int] {
        normalize(version).split(separator: ".").map { chunk in
            let digits = chunk.prefix { $0.isNumber }
            return Int(digits) ?? 0
        }
    }
}
