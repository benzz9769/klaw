import Cocoa
import WebKit
import AVFoundation
import ApplicationServices
import CoreGraphics
import ServiceManagement
import AudioToolbox

enum KeyKind: String, CaseIterable, Codable {
    case letter, space, enter, backspace, modifier, punct
}
enum KeyAction: String { case press, release }
enum MouseKind { case click, wheel }

struct PackDef: Codable {
    let id: String
    let name: String
    let category: String
    let icon: String
}

final class SoundEngine {
    static let shared = SoundEngine()

    let packs: [PackDef] = [
        // Keyboards (10)
        PackDef(id: "creamy_thock", name: "Creamy Thock", category: "keyboard", icon: "cream"),
        PackDef(id: "cherry_blue", name: "Cherry Blue", category: "keyboard", icon: "spark"),
        PackDef(id: "brown_tactile", name: "MX Brown Tactile", category: "keyboard", icon: "tactile"),
        PackDef(id: "topre_depth", name: "Topre Deep", category: "keyboard", icon: "ripple"),
        PackDef(id: "silent_cream", name: "Silent ASMR", category: "keyboard", icon: "moon"),
        PackDef(id: "matcha_linear", name: "Matcha Linear", category: "keyboard", icon: "leaf"),
        PackDef(id: "sakura_clicky", name: "Sakura Clicky", category: "keyboard", icon: "sakura"),
        PackDef(id: "sumi_ink", name: "Sumi Ink", category: "keyboard", icon: "ink"),
        PackDef(id: "take_bamboo", name: "Take Bamboo", category: "keyboard", icon: "bamboo"),
        PackDef(id: "washi_origami", name: "Washi Origami", category: "keyboard", icon: "fold"),
        // Mouse (1) — independent layer, listed as the 20th voice
        PackDef(id: "kumo_click", name: "Kumo Click", category: "mouse", icon: "mouse"),
        // Nature (4)
        PackDef(id: "ame_rain", name: "Ame Rain", category: "nature", icon: "rain"),
        PackDef(id: "kawa_stream", name: "Kawa Stream", category: "nature", icon: "stream"),
        PackDef(id: "kaze_wind", name: "Kaze Wind", category: "nature", icon: "wind"),
        PackDef(id: "yuki_snow", name: "Yuki Snow", category: "nature", icon: "snow"),
        // Instruments (5)
        PackDef(id: "koto", name: "Koto", category: "instrument", icon: "koto"),
        PackDef(id: "shamisen", name: "Shamisen", category: "instrument", icon: "shamisen"),
        PackDef(id: "fue", name: "Fue", category: "instrument", icon: "fue"),
        PackDef(id: "taiko", name: "Taiko", category: "instrument", icon: "taiko"),
        PackDef(id: "suzu", name: "Suzu", category: "instrument", icon: "suzu")
    ]

    static let mainPackIds: [String] = [
        "creamy_thock","cherry_blue","brown_tactile","topre_depth","silent_cream",
        "matcha_linear","sakura_clicky","sumi_ink","take_bamboo","washi_origami",
        "ame_rain","kawa_stream","kaze_wind","yuki_snow",
        "koto","shamisen","fue","taiko","suzu"
    ]

    private let engine = AVAudioEngine()
    private let submix = AVAudioMixerNode()
    private let eq = AVAudioUnitEQ(numberOfBands: 2)
    private var players: [AVAudioPlayerNode] = []
    private let playerCount = 24
    private var playerIndex = 0
    private var buffers: [String: [AVAudioPCMBuffer]] = [:] // key like "letter_press"
    private var mouseBuffers: [String: [AVAudioPCMBuffer]] = [:]
    private var letterPressCursor = 0
    private var letterReleaseCursor = 0
    private var clickCursor = 0
    private var wheelCursor = 0
    private let queue = DispatchQueue(label: "app.klaw.audio", qos: .userInteractive)
    private let ambienceQueue = DispatchQueue(label: "app.klaw.ambience", qos: .utility)
    private var connectedFormat: AVAudioFormat?
    private var eqConnected = false
    private var loadToken = 0
    private var ambiencePlayer: AVAudioPlayer?
    private var ambienceLoadedScene: String?
    private var callTimer: Timer?
    private var callClearWork: DispatchWorkItem?
    private var lastMouseClickTime: CFTimeInterval = 0
    private var lastWheelTime: CFTimeInterval = 0

    private(set) var selectedPackId: String
    var volume: Double { didSet { UserDefaults.standard.set(volume, forKey: "volume"); engine.mainMixerNode.outputVolume = Float(volume) } }
    var tone: Double { didSet { UserDefaults.standard.set(tone, forKey: "tone"); applyTone() } } // -1 deep ... +1 bright
    var globalListenEnabled: Bool { didSet { UserDefaults.standard.set(globalListenEnabled, forKey: "globalListenEnabled") } }
    var playRepeatOnHold: Bool { didSet { UserDefaults.standard.set(playRepeatOnHold, forKey: "playRepeatOnHold") } }
    var playSpecialKeys: Bool { didSet { UserDefaults.standard.set(playSpecialKeys, forKey: "playSpecialKeys") } }
    var playReleaseSounds: Bool { didSet { UserDefaults.standard.set(playReleaseSounds, forKey: "playReleaseSounds") } }
    var mouseSoundEnabled: Bool { didSet { UserDefaults.standard.set(mouseSoundEnabled, forKey: "mouseSoundEnabled") } }
    var mouseVolume: Double { didSet { UserDefaults.standard.set(mouseVolume, forKey: "mouseVolume") } }
    var autoQuietInCalls: Bool { didSet { UserDefaults.standard.set(autoQuietInCalls, forKey: "autoQuietInCalls"); refreshCallState(); syncAmbience() } }
    var muted: Bool { didSet { UserDefaults.standard.set(muted, forKey: "muted"); syncAmbience() } }
    var ambienceScene: String { didSet { UserDefaults.standard.set(ambienceScene, forKey: "ambienceScene"); syncAmbience() } }
    var ambienceVolume: Double { didSet { UserDefaults.standard.set(ambienceVolume, forKey: "ambienceVolume"); syncAmbience() } }
    private(set) var callActive: Bool = false
    private(set) var totalKeyCount: Int = 0
    private(set) var totalMouseCount: Int = 0
    private(set) var currentPackKeyCount: Int = 0
    var onPulse: ((String, String, String) -> Void)? // (label, kind, action)
    var onStateChange: (() -> Void)?

    var isQuiet: Bool { muted || (autoQuietInCalls && callActive) }

    init() {
        let d = UserDefaults.standard
        var saved = d.string(forKey: "selectedPackId") ?? "creamy_thock"
        if !Self.mainPackIds.contains(saved) { saved = "creamy_thock" }
        selectedPackId = saved
        volume = d.object(forKey: "volume") as? Double ?? 0.72
        tone = d.object(forKey: "tone") as? Double ?? 0.0
        globalListenEnabled = d.object(forKey: "globalListenEnabled") as? Bool ?? true
        playRepeatOnHold = d.object(forKey: "playRepeatOnHold") as? Bool ?? false
        playSpecialKeys = d.object(forKey: "playSpecialKeys") as? Bool ?? true
        playReleaseSounds = d.object(forKey: "playReleaseSounds") as? Bool ?? true
        mouseSoundEnabled = d.object(forKey: "mouseSoundEnabled") as? Bool ?? true
        mouseVolume = d.object(forKey: "mouseVolume") as? Double ?? 1.0
        autoQuietInCalls = d.object(forKey: "autoQuietInCalls") as? Bool ?? true
        muted = d.object(forKey: "muted") as? Bool ?? false
        let savedScene = d.string(forKey: "ambienceScene") ?? "none"
        ambienceScene = ["rain","stream","wind"].contains(savedScene) ? savedScene : "none"
        ambienceVolume = d.object(forKey: "ambienceVolume") as? Double ?? 0.4
        setupEngine()
        loadPack(saved)
        loadMouseSounds()
        startCallTimer()
    }

    var currentPack: PackDef { packs.first(where: {$0.id == selectedPackId}) ?? packs[0] }

    private func setupEngine() {
        for _ in 0..<playerCount {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            players.append(p)
        }
        engine.attach(submix)
        engine.attach(eq)
        eq.bands[0].filterType = .lowShelf
        eq.bands[0].frequency = 160
        eq.bands[0].bandwidth = 1.0
        eq.bands[0].bypass = false
        eq.bands[1].filterType = .highShelf
        eq.bands[1].frequency = 3200
        eq.bands[1].bandwidth = 1.0
        eq.bands[1].bypass = false
        eq.globalGain = 0
        applyTone()
        engine.mainMixerNode.outputVolume = Float(volume)
    }

    private func applyTone() {
        let t = max(-1.0, min(1.0, tone))
        eq.bands[0].gain = Float(-t * 4.5)
        eq.bands[1].gain = Float(t * 4.5)
    }

    private func ensureConnected(format: AVAudioFormat) {
        if let f = connectedFormat, eqConnected, engine.isRunning, f.sampleRate == format.sampleRate && f.channelCount == format.channelCount && f.commonFormat == format.commonFormat { return }
        if engine.isRunning { engine.stop() }
        for p in players { engine.disconnectNodeOutput(p) }
        if eqConnected {
            engine.disconnectNodeOutput(submix)
            engine.disconnectNodeOutput(eq)
        }
        for p in players { engine.connect(p, to: submix, format: format) }
        engine.connect(submix, to: eq, format: format)
        engine.connect(eq, to: engine.mainMixerNode, format: format)
        connectedFormat = format
        eqConnected = true
        engine.prepare()
        do { try engine.start() } catch { print("Audio engine restart error: \(error)") }
    }

    func setPack(_ id: String, previewAfterLoad: Bool = false) {
        guard Self.mainPackIds.contains(id) else { return }
        selectedPackId = id
        UserDefaults.standard.set(id, forKey: "selectedPackId")
        loadPack(id, previewAfterLoad: previewAfterLoad)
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

    private static func decodeFolder(_ base: URL) -> ([String: [AVAudioPCMBuffer]], Int) {
        var result: [String: [AVAudioPCMBuffer]] = [:]
        var count = 0
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) else { return (result, 0) }
        let wavs = items.filter { $0.pathExtension.lowercased() == "wav" }
        var groups: [String: [URL]] = [:]
        for url in wavs {
            let name = url.deletingPathExtension().lastPathComponent
            let parts = name.split(separator: "_")
            var key = name
            if parts.count >= 2, let _ = Int(parts.last!) {
                // letter_press_1 -> letter_press, mouse_wheel_1 -> mouse_wheel
                key = parts.dropLast().joined(separator: "_")
            }
            groups[key, default: []].append(url)
        }
        for (key, urls) in groups {
            let sorted = urls.sorted { $0.lastPathComponent < $1.lastPathComponent }
            var arr: [AVAudioPCMBuffer] = []
            for u in sorted {
                if let buf = loadBuffer(url: u) { arr.append(buf); count += 1 }
            }
            if !arr.isEmpty { result[key] = arr }
        }
        return (result, count)
    }

    func loadPack(_ id: String, previewAfterLoad: Bool = false) {
        loadToken += 1
        let token = loadToken
        let base = Self.soundsBaseURL().appendingPathComponent(id)
        queue.async { [weak self] in
            let (newBuffers, count) = Self.decodeFolder(base)
            let fmt = newBuffers.values.compactMap { $0.first?.format }.first
            DispatchQueue.main.async {
                guard let self = self, self.loadToken == token else { return }
                if let fmt = fmt { self.ensureConnected(format: fmt) }
                self.buffers = newBuffers
                self.currentPackKeyCount = count
                if previewAfterLoad { self.previewCurrentPack() }
                self.onStateChange?()
            }
        }
    }

    private func loadMouseSounds() {
        let base = Self.soundsBaseURL().appendingPathComponent("kumo_click")
        queue.async { [weak self] in
            let (newBuffers, _) = Self.decodeFolder(base)
            let fmt = newBuffers.values.compactMap { $0.first?.format }.first
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let fmt = fmt, self.connectedFormat == nil { self.ensureConnected(format: fmt) }
                self.mouseBuffers = newBuffers
            }
        }
    }

    private func startCallTimer() {
        callTimer?.invalidate()
        // Poll quickly enough to mute soon after a call starts, without needing mic permission.
        callTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in self?.refreshCallState() }
        refreshCallState()
    }

    func refreshCallState() {
        let detected = autoQuietInCalls ? CallQuietDetector.isCallActive() : false
        if detected {
            callClearWork?.cancel()
            callClearWork = nil
            if !callActive {
                callActive = true
                syncAmbience()
                onStateChange?()
            }
            return
        }
        // Hold quiet briefly so a short gap in the call does not unmute mid-sentence.
        guard callActive, callClearWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.callClearWork = nil
            let still = self.autoQuietInCalls ? CallQuietDetector.isCallActive() : false
            if !still && self.callActive {
                self.callActive = false
                self.syncAmbience()
                self.onStateChange?()
            }
        }
        callClearWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: work)
    }

    func syncAmbience() {
        let scene = ambienceScene
        guard scene != "none", scene != "off" else {
            if let p = ambiencePlayer { p.stop() }
            ambiencePlayer = nil
            ambienceLoadedScene = nil
            return
        }
        let url = Self.soundsBaseURL().appendingPathComponent("ambience").appendingPathComponent("\(scene).wav")
        if ambiencePlayer == nil || ambienceLoadedScene != scene {
            ambiencePlayer?.stop()
            guard let p = try? AVAudioPlayer(contentsOf: url) else { ambiencePlayer = nil; ambienceLoadedScene = nil; return }
            p.numberOfLoops = -1
            p.prepareToPlay()
            ambiencePlayer = p
            ambienceLoadedScene = scene
        }
        guard let p = ambiencePlayer else { return }
        if isQuiet || ambienceVolume <= 0.001 {
            p.setVolume(0, fadeDuration: 0.25)
            let expected = p
            let expectedScene = scene
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) { [weak self] in
                guard let self = self, self.ambiencePlayer === expected, self.ambienceLoadedScene == expectedScene, self.isQuiet || self.ambienceVolume <= 0.001 else { return }
                expected.stop()
            }
        } else {
            let target = Float(max(0, min(1, ambienceVolume)))
            if !p.isPlaying {
                p.volume = 0
                p.play()
                p.setVolume(target, fadeDuration: 0.45)
            } else {
                p.setVolume(target, fadeDuration: 0.3)
            }
        }
    }

    func play(kind: KeyKind, action: KeyAction, label: String) {
        if isQuiet { return }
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
            DispatchQueue.main.async { self.schedule(buf: buf, volume: 1) }
        }
    }

    func playMouse(_ kind: MouseKind) {
        guard mouseSoundEnabled, !isQuiet else { return }
        let now = CFAbsoluteTimeGetCurrent()
        if kind == .click {
            if now - lastMouseClickTime < 0.03 { return }
            lastMouseClickTime = now
            totalMouseCount += 1
        } else {
            if now - lastWheelTime < 0.045 { return }
            lastWheelTime = now
        }
        let label = (kind == .click) ? "Click" : "Wheel"
        DispatchQueue.main.async { [weak self] in self?.onPulse?(label, "mouse", "press") }
        queue.async { [weak self] in
            guard let self = self else { return }
            let key = (kind == .click) ? "mouse_press" : "mouse_wheel"
            guard let arr = self.mouseBuffers[key], !arr.isEmpty else { return }
            let buf: AVAudioPCMBuffer
            if kind == .click {
                buf = arr[self.clickCursor % arr.count]; self.clickCursor += 1
            } else {
                buf = arr[self.wheelCursor % arr.count]; self.wheelCursor += 1
            }
            let mouseGain = Float(max(0, min(1, self.mouseVolume)))
            DispatchQueue.main.async { self.schedule(buf: buf, volume: mouseGain) }
        }
    }

    private func schedule(buf: AVAudioPCMBuffer, volume: Float = 1) {
        guard connectedFormat != nil, eqConnected else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { print("Audio engine not running: \(error)"); return }
        }
        let node = players[playerIndex % players.count]
        playerIndex += 1
        node.stop()
        node.volume = max(0, min(1, volume))
        node.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !node.isPlaying { node.play() }
    }

    func previewCurrentPack() {
        let step: Double = (currentPack.category == "instrument") ? 0.25 : 0.135
        let seq: [(KeyKind,String)] = [(.letter,"K"),(.letter,"l"),(.letter,"a"),(.letter,"w"),(.space,"Space"),(.enter,"Enter")]
        for (i, item) in seq.enumerated() {
            let t = Double(i) * step
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in
                self?.play(kind: item.0, action: .press, label: item.1)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + t + 0.06) { [weak self] in
                self?.play(kind: item.0, action: .release, label: item.1)
            }
        }
    }

    func previewMouse() {
        if !mouseSoundEnabled { mouseSoundEnabled = true }
        let seq: [(Double, MouseKind)] = [(0.0,.click),(0.13,.click),(0.28,.wheel),(0.36,.wheel),(0.48,.click)]
        for (t, kind) in seq {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.playMouse(kind) }
        }
    }
}

final class KeyMonitorManager {
    private var globalDown: Any?
    private var globalUp: Any?
    private var localDown: Any?
    private var localUp: Any?
    private var globalMouseDown: Any?
    private var globalScroll: Any?
    private var localMouseDown: Any?
    private var localScroll: Any?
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
            globalMouseDown = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { _ in
                guard SoundEngine.shared.mouseSoundEnabled else { return }
                SoundEngine.shared.playMouse(.click)
            }
            globalScroll = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
                self?.handleScroll(event)
            }
        }
        // Mouse & wheel feedback inside Klaw itself works even without global listening.
        localMouseDown = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { event in
            guard SoundEngine.shared.mouseSoundEnabled else { return event }
            SoundEngine.shared.playMouse(.click)
            return event
        }
        localScroll = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            self?.handleScroll(event)
            return event
        }
    }

    private func handleScroll(_ event: NSEvent) {
        guard SoundEngine.shared.mouseSoundEnabled else { return }
        if max(abs(event.scrollingDeltaX), abs(event.scrollingDeltaY)) > 0.5 {
            SoundEngine.shared.playMouse(.wheel)
        }
    }

    func stop() {
        if let g = globalDown { NSEvent.removeMonitor(g); globalDown = nil }
        if let g = globalUp { NSEvent.removeMonitor(g); globalUp = nil }
        if let g = globalMouseDown { NSEvent.removeMonitor(g); globalMouseDown = nil }
        if let g = globalScroll { NSEvent.removeMonitor(g); globalScroll = nil }
        if let l = localDown { NSEvent.removeMonitor(l); localDown = nil }
        if let l = localUp { NSEvent.removeMonitor(l); localUp = nil }
        if let l = localMouseDown { NSEvent.removeMonitor(l); localMouseDown = nil }
        if let l = localScroll { NSEvent.removeMonitor(l); localScroll = nil }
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
        engine.onStateChange = { [weak self] in
            self?.pushState()
        }
        AppUpdater.shared.onChange = { [weak self] in
            self?.pushState()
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
            if let id = body["id"] as? String {
                let preview = (body["preview"] as? Bool) ?? false
                if id == "kumo_click" {
                    engine.mouseSoundEnabled = true
                    if preview { engine.previewMouse() }
                } else {
                    engine.setPack(id, previewAfterLoad: preview)
                }
                pushState(); AppDelegate.shared?.updateStatusMenu()
            }
        case "setSetting":
            if let key = body["key"] as? String {
                if key == "volume" { if let v = body["value"] as? Double { engine.volume = max(0, min(1, v)) } }
                else if key == "tone" { if let v = body["value"] as? Double { engine.tone = max(-1, min(1, v)) } }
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
                else if key == "mouseSoundEnabled" { if let v = body["value"] as? Bool { engine.mouseSoundEnabled = v } }
                else if key == "mouseVolume" { if let v = body["value"] as? Double { engine.mouseVolume = max(0, min(1, v)) } }
                else if key == "autoQuietInCalls" { if let v = body["value"] as? Bool { engine.autoQuietInCalls = v } }
                else if key == "muted" { if let v = body["value"] as? Bool { engine.muted = v } }
                else if key == "ambienceScene" {
                    if let v = body["value"] as? String, ["rain","stream","wind","none"].contains(v) { engine.ambienceScene = v }
                }
                else if key == "ambienceVolume" { if let v = body["value"] as? Double { engine.ambienceVolume = max(0, min(1, v)) } }
                pushState(); AppDelegate.shared?.updateStatusMenu()
            }
        case "preview":
            engine.previewCurrentPack()
        case "previewMouse":
            engine.previewMouse()
        case "setAppearance":
            if let mode = body["mode"] as? String { AppDelegate.shared?.applyAppearance(mode: mode) }
        case "openAccessibility":
            monitor.openAccessibilitySettings()
        case "openInputMonitoring":
            monitor.openInputMonitoringSettings()
        case "recheck":
            monitor.refreshPermissions(); monitor.restart(); pushState()
        case "requestPermission":
            monitor.requestPermissions(prompt: true); monitor.restart(); pushState()
        case "checkUpdate":
            AppUpdater.shared.check(userInitiated: true)
        case "installUpdate":
            AppUpdater.shared.installAvailableUpdate()
        case "openRelease":
            AppUpdater.shared.openReleasePage()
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
            "tone": engine.tone,
            "globalListenEnabled": engine.globalListenEnabled,
            "playRepeatOnHold": engine.playRepeatOnHold,
            "playSpecialKeys": engine.playSpecialKeys,
            "playReleaseSounds": engine.playReleaseSounds,
            "mouseSoundEnabled": engine.mouseSoundEnabled,
            "mouseVolume": engine.mouseVolume,
            "autoQuietInCalls": engine.autoQuietInCalls,
            "appVersion": AppUpdater.shared.currentVersion,
            "updatePhase": AppUpdater.shared.phase.rawValue,
            "updateMessage": AppUpdater.shared.message,
            "updateLatestVersion": AppUpdater.shared.latestVersion,
            "callQuietActive": engine.autoQuietInCalls && engine.callActive,
            "ambienceScene": engine.ambienceScene,
            "ambienceVolume": engine.ambienceVolume,
            "muted": engine.muted,
            "totalKeyCount": engine.totalKeyCount,
            "totalMouseCount": engine.totalMouseCount,
            "currentPackKeyCount": engine.currentPackKeyCount,
            "accessibilityTrusted": monitor.accessibilityTrusted,
            "packs": engine.packs.map { ["id":$0.id,"name":$0.name,"category":$0.category,"icon":$0.icon] }
        ]
        send(state)
    }

    func pushPulse(label: String, kind: String, action: String) {
        let payload: [String: Any] = ["type":"pulse","label":label,"kind":kind,"action":action,"totalKeyCount":engine.totalKeyCount,"totalMouseCount":engine.totalMouseCount]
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
        window.title = "Klaw 苔"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = NSColor(srgbRed: 0.945, green: 0.929, blue: 0.890, alpha: 1.0)
        window.appearance = NSAppearance(named: .aqua)
        window.minSize = NSSize(width: 1000, height: 700)
        window.center()
        window.contentView = webView
        window.setFrameAutosaveName("KlawMainWindow")
        window.delegate = self
        window.isReleasedWhenClosed = false
        self.window = window
        applyAppearance(mode: UserDefaults.standard.string(forKey: "klawAppearanceMode") ?? "light")

        setupStatusItem()
        loadHTML(webView: webView)

        bridge.monitor.requestPermissions(prompt: !AXIsProcessTrusted())
        bridge.monitor.start(promptForPermission: false)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            AppUpdater.shared.check(userInitiated: false)
        }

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

    func applyAppearance(mode: String) {
        let dark = (mode == "dark")
        window?.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window?.backgroundColor = dark
            ? NSColor(srgbRed: 0.055, green: 0.070, blue: 0.061, alpha: 1.0)
            : NSColor(srgbRed: 0.945, green: 0.929, blue: 0.890, alpha: 1.0)
        UserDefaults.standard.set(dark ? "dark" : "light", forKey: "klawAppearanceMode")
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
            NSColor.black.setStroke()
            // keycap outline
            let p = NSBezierPath(roundedRect: NSRect(x: 2.6, y: 2.6, width: 12.8, height: 12.8), xRadius: 3.3, yRadius: 3.3)
            p.lineWidth = 1.15
            p.stroke()
            // tiny torii gate inside the keycap
            let torii = NSBezierPath()
            torii.lineCapStyle = .round
            torii.lineJoinStyle = .round
            torii.lineWidth = 1.1
            torii.move(to: NSPoint(x: 5.5, y: 12.1))
            torii.curve(to: NSPoint(x: 12.5, y: 12.1), controlPoint1: NSPoint(x: 7.6, y: 12.9), controlPoint2: NSPoint(x: 10.4, y: 12.9))
            torii.move(to: NSPoint(x: 6.3, y: 10.4)); torii.line(to: NSPoint(x: 11.7, y: 10.4))
            torii.move(to: NSPoint(x: 9.0, y: 12.0)); torii.line(to: NSPoint(x: 9.0, y: 10.4))
            torii.move(to: NSPoint(x: 7.1, y: 11.7)); torii.line(to: NSPoint(x: 7.6, y: 6.9))
            torii.move(to: NSPoint(x: 10.9, y: 11.7)); torii.line(to: NSPoint(x: 10.4, y: 6.9))
            torii.stroke()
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
        for pack in SoundEngine.shared.packs where pack.category != "mouse" {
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
        let update = NSMenuItem(title: "ตรวจหาอัปเดต", action: #selector(menuCheckUpdate), keyEquivalent: "u")
        update.target = self
        menu.addItem(update)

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
    @objc func menuCheckUpdate() {
        showMainWindow()
        AppUpdater.shared.check(userInitiated: true)
        bridge.pushState()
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
        webView.loadHTMLString("<html><body style='background:#F1EDE3;color:#232722;font-family:sans-serif;padding:40px'>ไม่พบ index.html</body></html>", baseURL: nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { bridge.monitor.stop() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
