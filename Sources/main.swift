import Cocoa
import WebKit
import AVFoundation
import ApplicationServices
import CoreGraphics
import ServiceManagement

enum KeyKind: String, CaseIterable, Codable {
    case letter, space, enter, backspace, modifier, punct
}
enum KeyAction: String { case press, release }

struct PackDef: Codable {
    let id: String
    let name: String
    let mood: String
    let icon: String
    let color: String
    let accent: String
    let tag: String
}

final class SoundEngine {
    static let shared = SoundEngine()

    let packs: [PackDef] = [
        PackDef(id: "creamy_thock", name: "Creamy Thock", mood: "ทุ้มนุ่ม ลื่น ๆ แบบ ASMR", icon: "thock", color: "#8B6CFF", accent: "#7DD3FC", tag: "Linear / Thock"),
        PackDef(id: "cherry_blue", name: "Cherry MX Blue", mood: "คลิกชัด คม สดใส", icon: "clicky", color: "#4FC3F7", accent: "#F97316", tag: "Clicky"),
        PackDef(id: "brown_tactile", name: "MX Brown Tactile", mood: "Tactile กำลังดี นุ่มมือ", icon: "tactile", color: "#C08457", accent: "#A78BFA", tag: "Tactile"),
        PackDef(id: "topre_depth", name: "Topre Deep", mood: "ทุ้มลึก แน่น เงียบหรู", icon: "topre", color: "#7C6AE6", accent: "#93C5FD", tag: "Thock / Deep"),
        PackDef(id: "silent_cream", name: "Silent ASMR", mood: "เบา นุ่ม เงียบละมุน", icon: "silent", color: "#94A3B8", accent: "#C4B5FD", tag: "Silent / Linear")
    ]

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private let playerCount = 24
    private var playerIndex = 0
    private var buffers: [String: [AVAudioPCMBuffer]] = [:] // key like "letter_press"
    private var letterPressCursor = 0
    private var letterReleaseCursor = 0
    private let queue = DispatchQueue(label: "app.klaw.audio", qos: .userInteractive)
    private var connectedFormat: AVAudioFormat?

    private(set) var selectedPackId: String
    var volume: Double { didSet { UserDefaults.standard.set(volume, forKey: "volume"); engine.mainMixerNode.outputVolume = Float(volume) } }
    var globalListenEnabled: Bool { didSet { UserDefaults.standard.set(globalListenEnabled, forKey: "globalListenEnabled") } }
    var playRepeatOnHold: Bool { didSet { UserDefaults.standard.set(playRepeatOnHold, forKey: "playRepeatOnHold") } }
    var playSpecialKeys: Bool { didSet { UserDefaults.standard.set(playSpecialKeys, forKey: "playSpecialKeys") } }
    var playReleaseSounds: Bool { didSet { UserDefaults.standard.set(playReleaseSounds, forKey: "playReleaseSounds") } }
    var muted: Bool { didSet { UserDefaults.standard.set(muted, forKey: "muted") } }
    private(set) var totalKeyCount: Int = 0
    private(set) var currentPackKeyCount: Int = 0
    var onPulse: ((String, String, String) -> Void)? // (label, kind, action)

    init() {
        let d = UserDefaults.standard
        var saved = d.string(forKey: "selectedPackId") ?? "creamy_thock"
        let valid = ["creamy_thock","cherry_blue","brown_tactile","topre_depth","silent_cream"]
        if !valid.contains(saved) { saved = "creamy_thock" } // migrate old ids
        selectedPackId = saved
        volume = d.object(forKey: "volume") as? Double ?? 0.72
        globalListenEnabled = d.object(forKey: "globalListenEnabled") as? Bool ?? true
        playRepeatOnHold = d.object(forKey: "playRepeatOnHold") as? Bool ?? false
        playSpecialKeys = d.object(forKey: "playSpecialKeys") as? Bool ?? true
        playReleaseSounds = d.object(forKey: "playReleaseSounds") as? Bool ?? true
        muted = d.object(forKey: "muted") as? Bool ?? false
        setupEngine()
        loadPack(saved)
    }

    var currentPack: PackDef { packs.first(where: {$0.id == selectedPackId}) ?? packs[0] }

    private func setupEngine() {
        for _ in 0..<playerCount {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            players.append(p)
        }
        engine.mainMixerNode.outputVolume = Float(volume)
        do { try engine.start() } catch { print("Audio engine start error: \(error)") }
    }

    private func ensureConnected(format: AVAudioFormat) {
        if let f = connectedFormat, f.sampleRate == format.sampleRate && f.channelCount == format.channelCount && f.commonFormat == format.commonFormat { return }
        if engine.isRunning { engine.pause() }
        for p in players { engine.disconnectNodeOutput(p); engine.connect(p, to: engine.mainMixerNode, format: format) }
        connectedFormat = format
        do { try engine.start() } catch { print("Audio engine restart error: \(error)") }
    }

    func setPack(_ id: String) {
        guard packs.contains(where: {$0.id == id}) else { return }
        selectedPackId = id
        UserDefaults.standard.set(id, forKey: "selectedPackId")
        loadPack(id)
    }

    func loadPack(_ id: String) {
        queue.async { [weak self] in
            guard let self = self else { return }
            let base = Self.soundsBaseURL().appendingPathComponent(id)
            var newBuffers: [String: [AVAudioPCMBuffer]] = [:]
            var count = 0
            let fm = FileManager.default
            guard let items = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) else { return }
            let wavs = items.filter { $0.pathExtension.lowercased() == "wav" }
            // group by base name: letter_press_1.wav -> key "letter_press"
            var groups: [String: [URL]] = [:]
            for url in wavs {
                let name = url.deletingPathExtension().lastPathComponent
                // strip trailing _<number> for grouping
                let parts = name.split(separator: "_")
                var key = name
                if parts.count >= 3, let _ = Int(parts.last!) {
                    // e.g. letter_press_1 -> letter_press
                    key = parts.dropLast().joined(separator: "_")
                } else if parts.count == 2, let _ = Int(parts.last!) {
                    // e.g. something_1
                    key = parts.dropLast().joined(separator: "_")
                } else {
                    key = name // e.g. space_press
                }
                groups[key, default: []].append(url)
            }
            for (key, urls) in groups {
                let sorted = urls.sorted { $0.lastPathComponent < $1.lastPathComponent }
                var arr: [AVAudioPCMBuffer] = []
                for u in sorted {
                    if let buf = Self.loadBuffer(url: u) { arr.append(buf); count += 1 }
                }
                if !arr.isEmpty { newBuffers[key] = arr }
            }
            let fmt = newBuffers.values.compactMap { $0.first?.format }.first
            DispatchQueue.main.async {
                if let fmt = fmt { self.ensureConnected(format: fmt) }
                self.buffers = newBuffers
                self.currentPackKeyCount = count
            }
        }
    }

    private static func soundsBaseURL() -> URL {
        if let res = Bundle.main.resourceURL {
            let bundled = res.appendingPathComponent("Sounds")
            if FileManager.default.fileExists(atPath: bundled.path) { return bundled }
        }
        let exec = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let local = exec.appendingPathComponent("../Resources/Sounds")
        if FileManager.default.fileExists(atPath: local.path) { return local }
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/Sounds")
    }

    private static func loadBuffer(url: URL) -> AVAudioPCMBuffer? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let file = try AVAudioFile(forReading: url)
            let format = file.processingFormat
            let frameCount = AVAudioFrameCount(file.length)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
            try file.read(into: buffer)
            return buffer
        } catch {
            print("load buffer error \(url.lastPathComponent): \(error)")
            return nil
        }
    }

    func play(kind: KeyKind, action: KeyAction, label: String) {
        if muted { return }
        if !playSpecialKeys && kind == .modifier { return }
        if action == .release && !playReleaseSounds { return }
        if action == .press { totalKeyCount += 1 }
        let kindStr = kind.rawValue
        let actionStr = action.rawValue
        let l = label
        DispatchQueue.main.async { [weak self] in self?.onPulse?(l, kindStr, actionStr) }
        queue.async { [weak self] in
            guard let self = self else { return }
            let key = "\(kindStr)_\(actionStr)"
            guard let arr = self.buffers[key], !arr.isEmpty else { return }
            let buf: AVAudioPCMBuffer
            if kind == .letter {
                if action == .press { buf = arr[self.letterPressCursor % arr.count]; self.letterPressCursor += 1 }
                else { buf = arr[self.letterReleaseCursor % arr.count]; self.letterReleaseCursor += 1 }
            } else {
                buf = arr[0]
            }
            self.schedule(buf: buf)
        }
    }

    private func schedule(buf: AVAudioPCMBuffer) {
        guard connectedFormat != nil else { return }
        if !engine.isRunning { try? engine.start() }
        let node = players[playerIndex % players.count]
        playerIndex += 1
        node.stop()
        node.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !node.isPlaying { node.play() }
    }

    func previewCurrentPack() {
        let seq: [(KeyKind,String)] = [(.letter,"K"),(.letter,"l"),(.letter,"a"),(.letter,"w"),(.space,"Space"),(.enter,"Enter")]
        for (i, item) in seq.enumerated() {
            let t = Double(i) * 0.14
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in
                self?.play(kind: item.0, action: .press, label: item.1)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + t + 0.06) { [weak self] in
                self?.play(kind: item.0, action: .release, label: item.1)
            }
        }
    }
}

final class KeyMonitorManager {
    private var globalDown: Any?
    private var globalUp: Any?
    private var localDown: Any?
    private var localUp: Any?
    private(set) var accessibilityTrusted: Bool = false
    weak var bridge: Bridge?

    func refreshPermissions() { accessibilityTrusted = AXIsProcessTrusted() }

    func requestPermissions(prompt: Bool) {
        if prompt {
            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(opts)
            _ = CGRequestListenEventAccess()
        }
        refreshPermissions()
    }

    func openAccessibilitySettings() {
        requestPermissions(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(url) }
    }
    func openInputMonitoringSettings() {
        requestPermissions(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") { NSWorkspace.shared.open(url) }
    }

    func start(promptForPermission: Bool = false) {
        stop()
        if promptForPermission { requestPermissions(prompt: true) } else { refreshPermissions() }
        localDown = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            self?.handle(event: event, action: .press, isGlobal: false)
            return event
        }
        localUp = NSEvent.addLocalMonitorForEvents(matching: [.keyUp]) { [weak self] event in
            self?.handle(event: event, action: .release, isGlobal: false)
            return event
        }
        if SoundEngine.shared.globalListenEnabled {
            globalDown = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
                self?.handle(event: event, action: .press, isGlobal: true)
            }
            globalUp = NSEvent.addGlobalMonitorForEvents(matching: [.keyUp]) { [weak self] event in
                self?.handle(event: event, action: .release, isGlobal: true)
            }
        }
    }

    func stop() {
        if let g = globalDown { NSEvent.removeMonitor(g); globalDown = nil }
        if let g = globalUp { NSEvent.removeMonitor(g); globalUp = nil }
        if let l = localDown { NSEvent.removeMonitor(l); localDown = nil }
        if let l = localUp { NSEvent.removeMonitor(l); localUp = nil }
    }

    func restart() { start(promptForPermission: false); bridge?.pushState() }

    private func handle(event: NSEvent, action: KeyAction, isGlobal: Bool) {
        let engine = SoundEngine.shared
        if action == .press && event.isARepeat && !engine.playRepeatOnHold { return }
        let code = event.keyCode
        if isModifierKeyCode(code) {
            if !engine.playSpecialKeys { return }
            engine.play(kind: .modifier, action: action, label: modifierName(code))
            return
        }
        let chars = event.charactersIgnoringModifiers ?? ""
        let kind = kindFor(code: code, chars: chars)
        if kind == .modifier && !engine.playSpecialKeys { return }
        engine.play(kind: kind, action: action, label: labelFor(code: code, chars: chars))
    }

    private func isModifierKeyCode(_ code: UInt16) -> Bool { [54,55,56,57,58,59,60,61,62,63,179].contains(code) }
    private func modifierName(_ code: UInt16) -> String {
        switch code {
        case 54,55: return "Command"
        case 56,60: return "Shift"
        case 58,61: return "Option"
        case 59,62: return "Control"
        case 57: return "CapsLock"
        case 63: return "Fn"
        default: return "Modifier"
        }
    }
    private func kindFor(code: UInt16, chars: String) -> KeyKind {
        switch code {
        case 49: return .space
        case 36,76: return .enter
        case 51: return .backspace
        case 54,55,56,57,58,59,60,61,62,63,179: return .modifier
        default:
            if let c = chars.unicodeScalars.first, CharacterSet.punctuationCharacters.contains(c) || CharacterSet.symbols.contains(c) { return .punct }
            return .letter
        }
    }
    private func labelFor(code: UInt16, chars: String) -> String {
        switch code {
        case 49: return "Space"
        case 36: return "Return"
        case 76: return "Enter"
        case 51: return "Delete"
        case 48: return "Tab"
        case 53: return "Esc"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        default:
            let t = chars.uppercased()
            if t.isEmpty { return "Key" }
            return String(t.prefix(2))
        }
    }
}

final class Bridge: NSObject, WKScriptMessageHandler {
    weak var webView: WKWebView?
    let monitor = KeyMonitorManager()
    let engine = SoundEngine.shared

    override init() {
        super.init()
        monitor.bridge = self
        engine.onPulse = { [weak self] label, kind, action in
            self?.pushPulse(label: label, kind: kind, action: action)
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "ready":
            pushState()
        case "play":
            let kindStr = body["kind"] as? String ?? "letter"
            let label = body["label"] as? String ?? "Key"
            let actionStr = body["action"] as? String ?? "press"
            let kind = KeyKind(rawValue: kindStr) ?? .letter
            let action = KeyAction(rawValue: actionStr) ?? .press
            engine.play(kind: kind, action: action, label: label)
        case "setPack":
            if let id = body["id"] as? String { engine.setPack(id); pushState(); AppDelegate.shared?.updateStatusMenu() }
        case "setSetting":
            if let key = body["key"] as? String {
                if key == "volume" { if let v = body["value"] as? Double { engine.volume = max(0, min(1, v)) } }
                else if key == "globalListenEnabled" {
                    if let v = body["value"] as? Bool {
                        engine.globalListenEnabled = v
                        if v && !monitor.accessibilityTrusted { monitor.requestPermissions(prompt: true); monitor.openAccessibilitySettings() }
                        monitor.restart()
                    }
                }
                else if key == "playRepeatOnHold" { if let v = body["value"] as? Bool { engine.playRepeatOnHold = v } }
                else if key == "playSpecialKeys" { if let v = body["value"] as? Bool { engine.playSpecialKeys = v } }
                else if key == "playReleaseSounds" { if let v = body["value"] as? Bool { engine.playReleaseSounds = v } }
                else if key == "muted" { if let v = body["value"] as? Bool { engine.muted = v } }
                pushState(); AppDelegate.shared?.updateStatusMenu()
            }
        case "preview":
            engine.previewCurrentPack()
        case "openAccessibility":
            monitor.openAccessibilitySettings()
        case "openInputMonitoring":
            monitor.openInputMonitoringSettings()
        case "recheck":
            monitor.refreshPermissions(); monitor.restart(); pushState()
        case "requestPermission":
            monitor.requestPermissions(prompt: true); monitor.restart(); pushState()
        default:
            break
        }
    }

    func pushState() {
        monitor.refreshPermissions()
        let state: [String: Any] = [
            "type": "state",
            "selectedPackId": engine.selectedPackId,
            "volume": engine.volume,
            "globalListenEnabled": engine.globalListenEnabled,
            "playRepeatOnHold": engine.playRepeatOnHold,
            "playSpecialKeys": engine.playSpecialKeys,
            "playReleaseSounds": engine.playReleaseSounds,
            "muted": engine.muted,
            "totalKeyCount": engine.totalKeyCount,
            "currentPackKeyCount": engine.currentPackKeyCount,
            "accessibilityTrusted": monitor.accessibilityTrusted,
            "packs": engine.packs.map { ["id":$0.id,"name":$0.name,"mood":$0.mood,"icon":$0.icon,"color":$0.color,"accent":$0.accent,"tag":$0.tag] }
        ]
        send(state)
    }

    func pushPulse(label: String, kind: String, action: String) {
        let payload: [String: Any] = ["type":"pulse","label":label,"kind":kind,"action":action,"totalKeyCount":engine.totalKeyCount]
        send(payload)
    }

    private func send(_ obj: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: []),
              let json = String(data: data, encoding: .utf8) else { return }
        let js = "window.klaw && window.klaw.receive(\(json));"
        DispatchQueue.main.async { [weak self] in self?.webView?.evaluateJavaScript(js, completionHandler: nil) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static weak var shared: AppDelegate?
    var window: NSWindow!
    let bridge = Bridge()
    var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.regular)

        let config = WKWebViewConfiguration()
        let ucc = WKUserContentController()
        ucc.add(bridge, name: "klaw")
        config.userContentController = ucc
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")

        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1180, height: 860), configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        bridge.webView = webView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 860),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Klaw"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = NSColor(calibratedRed: 0.04, green: 0.035, blue: 0.09, alpha: 1.0)
        window.minSize = NSSize(width: 1000, height: 700)
        window.center()
        window.contentView = webView
        window.setFrameAutosaveName("KlawMainWindow")
        window.delegate = self
        window.isReleasedWhenClosed = false
        self.window = window

        setupStatusItem()
        loadHTML(webView: webView)

        bridge.monitor.requestPermissions(prompt: !AXIsProcessTrusted())
        bridge.monitor.start(promptForPermission: false)
        NSApp.activate(ignoringOtherApps: true)

        // launch fade-in
        window.alphaValue = 0
        window.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.35
            window.animator().alphaValue = 1
        }

        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            let was = self.bridge.monitor.accessibilityTrusted
            self.bridge.monitor.refreshPermissions()
            if self.bridge.monitor.accessibilityTrusted != was { self.bridge.monitor.restart() }
            self.bridge.pushState()
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // hide to menu bar instead of quitting
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            sender.animator().alphaValue = 0
        }, completionHandler: {
            sender.orderOut(nil)
            sender.alphaValue = 1
        })
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    func showMainWindow() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if window.alphaValue < 1 { window.alphaValue = 1 }
    }

    func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = item.button {
            btn.image = makeStatusIcon()
            btn.image?.isTemplate = true
            btn.toolTip = "Klaw"
        }
        item.menu = buildStatusMenu()
        statusItem = item
    }

    func makeStatusIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            let p = NSBezierPath(roundedRect: NSRect(x: 3, y: 3, width: 12, height: 12), xRadius: 3, yRadius: 3)
            NSColor.black.setStroke()
            p.lineWidth = 1.2
            p.stroke()
            // inner K
            let k = NSBezierPath()
            k.move(to: NSPoint(x: 7.2, y: 6.2)); k.line(to: NSPoint(x: 7.2, y: 11.8))
            k.move(to: NSPoint(x: 7.2, y: 9)); k.line(to: NSPoint(x: 10.8, y: 11.6))
            k.move(to: NSPoint(x: 7.2, y: 9)); k.line(to: NSPoint(x: 11.0, y: 6.2))
            k.lineWidth = 1.1
            k.stroke()
            return true
        }
        img.isTemplate = true
        return img
    }

    func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()
        let open = NSMenuItem(title: "เปิดหน้าต่าง Klaw", action: #selector(menuShow), keyEquivalent: "o")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())

        let mute = NSMenuItem(title: SoundEngine.shared.muted ? "เปิดเสียงกลับ" : "หยุดเสียงชั่วคราว", action: #selector(menuToggleMute), keyEquivalent: "m")
        mute.target = self
        menu.addItem(mute)

        // packs submenu
        let packsItem = NSMenuItem(title: "เลือกชุดเสียง", action: nil, keyEquivalent: "")
        let packsMenu = NSMenu()
        for pack in SoundEngine.shared.packs {
            let it = NSMenuItem(title: "\(pack.name)", action: #selector(menuSelectPack(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = pack.id
            it.state = (pack.id == SoundEngine.shared.selectedPackId) ? .on : .off
            packsMenu.addItem(it)
        }
        packsItem.submenu = packsMenu
        menu.addItem(packsItem)

        menu.addItem(.separator())
        let global = NSMenuItem(title: "ฟังเสียงทั่วเครื่อง", action: #selector(menuToggleGlobal), keyEquivalent: "")
        global.target = self; global.state = SoundEngine.shared.globalListenEnabled ? .on : .off
        menu.addItem(global)
        let rep = NSMenuItem(title: "เล่นเสียงเมื่อกดค้าง", action: #selector(menuToggleRepeat), keyEquivalent: "")
        rep.target = self; rep.state = SoundEngine.shared.playRepeatOnHold ? .on : .off
        menu.addItem(rep)
        let special = NSMenuItem(title: "เสียงปุ่มพิเศษ (Modifier)", action: #selector(menuToggleSpecial), keyEquivalent: "")
        special.target = self; special.state = SoundEngine.shared.playSpecialKeys ? .on : .off
        menu.addItem(special)
        let rel = NSMenuItem(title: "เสียงปล่อยปุ่ม (Release)", action: #selector(menuToggleRelease), keyEquivalent: "")
        rel.target = self; rel.state = SoundEngine.shared.playReleaseSounds ? .on : .off
        menu.addItem(rel)

        menu.addItem(.separator())
        let login = NSMenuItem(title: "เริ่มทำงานเมื่อเปิดเครื่อง", action: #selector(menuToggleLogin), keyEquivalent: "")
        login.target = self
        login.state = isLaunchAtLoginEnabled() ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "ออกจาก Klaw", action: #selector(menuQuit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        return menu
    }

    func updateStatusMenu() {
        statusItem?.menu = buildStatusMenu()
    }

    @objc func menuShow() { showMainWindow() }
    @objc func menuToggleMute() { SoundEngine.shared.muted.toggle(); bridge.pushState(); updateStatusMenu() }
    @objc func menuSelectPack(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        SoundEngine.shared.setPack(id); bridge.pushState(); updateStatusMenu()
    }
    @objc func menuToggleGlobal() {
        let e = SoundEngine.shared
        e.globalListenEnabled.toggle()
        if e.globalListenEnabled && !bridge.monitor.accessibilityTrusted { bridge.monitor.requestPermissions(prompt: true); bridge.monitor.openAccessibilitySettings() }
        bridge.monitor.restart(); bridge.pushState(); updateStatusMenu()
    }
    @objc func menuToggleRepeat() { SoundEngine.shared.playRepeatOnHold.toggle(); bridge.pushState(); updateStatusMenu() }
    @objc func menuToggleSpecial() { SoundEngine.shared.playSpecialKeys.toggle(); bridge.pushState(); updateStatusMenu() }
    @objc func menuToggleRelease() { SoundEngine.shared.playReleaseSounds.toggle(); bridge.pushState(); updateStatusMenu() }
    @objc func menuToggleLogin() {
        do {
            if isLaunchAtLoginEnabled() { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            print("Launch at login error: \(error)")
        }
        updateStatusMenu()
    }
    @objc func menuQuit() { NSApp.terminate(nil) }

    func isLaunchAtLoginEnabled() -> Bool {
        return SMAppService.mainApp.status == .enabled
    }

    func loadHTML(webView: WKWebView) {
        if let res = Bundle.main.resourceURL {
            let url = res.appendingPathComponent("index.html")
            if FileManager.default.fileExists(atPath: url.path) { webView.loadFileURL(url, allowingReadAccessTo: res); return }
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let dev = cwd.appendingPathComponent("Resources/index.html")
        if FileManager.default.fileExists(atPath: dev.path) { webView.loadFileURL(dev, allowingReadAccessTo: dev.deletingLastPathComponent()); return }
        webView.loadHTMLString("<html><body style='background:#0F0F23;color:white;font-family:sans-serif;padding:40px'>ไม่พบ index.html</body></html>", baseURL: nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { bridge.monitor.stop() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
