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
enum MouseKind: String {
    case left, right, other, wheelUp, wheelDown
    var isWheel: Bool { self == .wheelUp || self == .wheelDown }
}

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
        PackDef(id: "suzu", name: "Suzu", category: "instrument", icon: "suzu"),
        // v3.2 premium keyboards and instruments
        PackDef(id: "walnut_tactile", name: "Walnut Tactile", category: "keyboard", icon: "tactile"),
        PackDef(id: "ivory_marbly", name: "Ivory Marbly", category: "keyboard", icon: "cream"),
        PackDef(id: "aluminium_clack", name: "Aluminium Clack", category: "keyboard", icon: "spark"),
        PackDef(id: "gasket_velvet", name: "Gasket Velvet", category: "keyboard", icon: "moon"),
        PackDef(id: "hall_effect", name: "Hall Effect", category: "keyboard", icon: "ripple"),
        PackDef(id: "upright_piano", name: "Upright Piano", category: "instrument", icon: "note"),
        PackDef(id: "nylon_guitar", name: "Nylon Guitar", category: "instrument", icon: "koto"),
        PackDef(id: "ranad_ek", name: "Ranad Ek", category: "instrument", icon: "taiko"),
        // v3.2 mice
        PackDef(id: "optical_snap", name: "Optical Snap", category: "mouse", icon: "mouse"),
        PackDef(id: "mechanical_crisp", name: "Mechanical Crisp", category: "mouse", icon: "mouse"),
        PackDef(id: "heavy_alloy", name: "Heavy Alloy", category: "mouse", icon: "mouse"),
        PackDef(id: "night_stealth", name: "Night Stealth", category: "mouse", icon: "mouse"),
        PackDef(id: "arcade_pulse", name: "Arcade Pulse", category: "mouse", icon: "mouse"),
        PackDef(id: "kalimba_tap", name: "Kalimba Tap", category: "mouse", icon: "suzu"),
        PackDef(id: "marimba_pop", name: "Marimba Pop", category: "mouse", icon: "taiko"),
        PackDef(id: "glass_harp_bells", name: "Glass Harp Bells", category: "mouse", icon: "spark")
    ]

    static let mainPackIds: [String] = [
        "creamy_thock","cherry_blue","brown_tactile","topre_depth","silent_cream",
        "matcha_linear","sakura_clicky","sumi_ink","take_bamboo","washi_origami",
        "ame_rain","kawa_stream","kaze_wind","yuki_snow",
        "koto","shamisen","fue","taiko","suzu",
        "walnut_tactile","ivory_marbly","aluminium_clack","gasket_velvet","hall_effect",
        "upright_piano","nylon_guitar","ranad_ek"
    ]

    static let mousePackIds: [String] = [
        "kumo_click","optical_snap","mechanical_crisp","heavy_alloy","night_stealth",
        "arcade_pulse","kalimba_tap","marimba_pop","glass_harp_bells"
    ]

    static let pitchedPackIds: Set<String> = ["upright_piano", "nylon_guitar", "ranad_ek", "koto", "shamisen", "fue", "taiko", "suzu"]

    private let engine = AVAudioEngine()
    private let keyboardMixer = AVAudioMixerNode()
    private let mouseMixer = AVAudioMixerNode()
    private let cutsceneMixer = AVAudioMixerNode()
    private let masterMixer = AVAudioMixerNode()
    private let eq = AVAudioUnitEQ(numberOfBands: 2)
    private var keyboardPlayers: [AVAudioPlayerNode] = []
    private var mousePlayers: [AVAudioPlayerNode] = []
    private var cutscenePlayers: [AVAudioPlayerNode] = []
    private var keyboardIndex = 0
    private var mouseIndex = 0
    private var cutsceneIndex = 0
    private var buffers: [String: [AVAudioPCMBuffer]] = [:] // key like "letter_press"
    private var mouseBuffers: [String: [AVAudioPCMBuffer]] = [:]
    private var ranadBuffers: [String: AVAudioPCMBuffer] = [:]
    private var letterPressCursor = 0
    private var letterReleaseCursor = 0
    private var mouseCursors: [String: Int] = [:]
    private var lastMouseKey: String = ""
    var windowVisible = true
    private(set) var cutsceneActive = false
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
    private(set) var selectedMousePackId: String
    var volume: Double { didSet { UserDefaults.standard.set(volume, forKey: "volume"); keyboardMixer.outputVolume = Float(volume) } }
    var tone: Double { didSet { UserDefaults.standard.set(tone, forKey: "tone"); applyTone() } } // -1 deep ... +1 bright
    var globalListenEnabled: Bool { didSet { UserDefaults.standard.set(globalListenEnabled, forKey: "globalListenEnabled") } }
    var playRepeatOnHold: Bool { didSet { UserDefaults.standard.set(playRepeatOnHold, forKey: "playRepeatOnHold") } }
    var playSpecialKeys: Bool { didSet { UserDefaults.standard.set(playSpecialKeys, forKey: "playSpecialKeys") } }
    var playReleaseSounds: Bool { didSet { UserDefaults.standard.set(playReleaseSounds, forKey: "playReleaseSounds") } }
    var mouseSoundEnabled: Bool { didSet { UserDefaults.standard.set(mouseSoundEnabled, forKey: "mouseSoundEnabled") } }
    var mouseVolume: Double { didSet { UserDefaults.standard.set(mouseVolume, forKey: "mouseVolume"); mouseMixer.outputVolume = Float(mouseVolume) } }
    var autoQuietInCalls: Bool { didSet { UserDefaults.standard.set(autoQuietInCalls, forKey: "autoQuietInCalls"); refreshCallState(); syncAmbience() } }
    var muted: Bool { didSet { UserDefaults.standard.set(muted, forKey: "muted"); syncAmbience(); if muted { CutscenePlayer.shared.skip() } } }
    var ranadCutsceneEnabled: Bool { didSet { UserDefaults.standard.set(ranadCutsceneEnabled, forKey: "ranadCutsceneEnabled") } }
    var ranadVoiceEnabled: Bool { didSet { UserDefaults.standard.set(ranadVoiceEnabled, forKey: "ranadVoiceEnabled") } }
    var effectLevel: Double { didSet { UserDefaults.standard.set(effectLevel, forKey: "effectLevel") } }
    private var mouseLoadToken = 0
    private var savedAmbienceVolume: Double = 0.4
    var ambienceScene: String { didSet { UserDefaults.standard.set(ambienceScene, forKey: "ambienceScene"); syncAmbience() } }
    var ambienceVolume: Double { didSet { UserDefaults.standard.set(ambienceVolume, forKey: "ambienceVolume"); syncAmbience() } }
    private(set) var callActive: Bool = false
    private(set) var totalKeyCount: Int = 0
    private(set) var totalMouseCount: Int = 0
    private(set) var currentPackKeyCount: Int = 0
    var onPulse: ((String, String, String) -> Void)? // (label, kind, action)
    var onStateChange: (() -> Void)?

    var isQuiet: Bool { muted || (autoQuietInCalls && callActive) || cutsceneActive }

    init() {
        let d = UserDefaults.standard
        var saved = d.string(forKey: "selectedPackId") ?? "creamy_thock"
        if !Self.mainPackIds.contains(saved) { saved = "creamy_thock" }
        selectedPackId = saved
        var savedMouse = d.string(forKey: "selectedMousePackId") ?? "kumo_click"
        if !Self.mousePackIds.contains(savedMouse) { savedMouse = "kumo_click" }
        selectedMousePackId = savedMouse
        volume = d.object(forKey: "volume") as? Double ?? 0.72
        tone = d.object(forKey: "tone") as? Double ?? 0.0
        globalListenEnabled = d.object(forKey: "globalListenEnabled") as? Bool ?? true
        playRepeatOnHold = d.object(forKey: "playRepeatOnHold") as? Bool ?? false
        playSpecialKeys = d.object(forKey: "playSpecialKeys") as? Bool ?? true
        playReleaseSounds = d.object(forKey: "playReleaseSounds") as? Bool ?? true
        mouseSoundEnabled = d.object(forKey: "mouseSoundEnabled") as? Bool ?? true
        let storedMouse = d.object(forKey: "mouseVolume") as? Double ?? 1.0
        if d.object(forKey: "mouseVolumeMigratedV32") == nil, d.object(forKey: "volume") != nil {
            // v3.1 multiplied mouse samples by master volume and mouse volume.
            mouseVolume = max(0, min(1, volume * storedMouse))
            d.set(true, forKey: "mouseVolumeMigratedV32")
        } else {
            mouseVolume = d.object(forKey: "mouseVolumeMigratedV32") == nil ? 0.85 : storedMouse
            if d.object(forKey: "mouseVolumeMigratedV32") == nil { d.set(true, forKey: "mouseVolumeMigratedV32") }
        }
        autoQuietInCalls = d.object(forKey: "autoQuietInCalls") as? Bool ?? true
        muted = d.object(forKey: "muted") as? Bool ?? false
        ranadCutsceneEnabled = d.object(forKey: "ranadCutsceneEnabled") as? Bool ?? true
        ranadVoiceEnabled = d.object(forKey: "ranadVoiceEnabled") as? Bool ?? true
        effectLevel = d.object(forKey: "effectLevel") as? Double ?? 0.8
        let savedScene = d.string(forKey: "ambienceScene") ?? "none"
        ambienceScene = ["rain","stream","wind"].contains(savedScene) ? savedScene : "none"
        ambienceVolume = d.object(forKey: "ambienceVolume") as? Double ?? 0.4
        setupEngine()
        loadPack(saved)
        loadMousePack(savedMouse)
        startCallTimer()
        CutscenePlayer.shared.onEvent = { [weak self] payload in
            self?.handleCutsceneEvent(payload)
        }
    }

    var currentPack: PackDef { packs.first(where: {$0.id == selectedPackId}) ?? packs[0] }

    private func setupEngine() {
        for _ in 0..<16 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            keyboardPlayers.append(p)
        }
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            mousePlayers.append(p)
        }
        for _ in 0..<6 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            cutscenePlayers.append(p)
        }
        engine.attach(keyboardMixer)
        engine.attach(mouseMixer)
        engine.attach(cutsceneMixer)
        engine.attach(masterMixer)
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
        keyboardMixer.outputVolume = Float(volume)
        mouseMixer.outputVolume = Float(mouseVolume)
        cutsceneMixer.outputVolume = 1
        masterMixer.outputVolume = 1
        engine.mainMixerNode.outputVolume = 1
    }

    private func applyTone() {
        let t = max(-1.0, min(1.0, tone))
        eq.bands[0].gain = Float(-t * 4.5)
        eq.bands[1].gain = Float(t * 4.5)
    }

    private func ensureConnected(format: AVAudioFormat) {
        if let f = connectedFormat, eqConnected, engine.isRunning, f.sampleRate == format.sampleRate && f.channelCount == format.channelCount && f.commonFormat == format.commonFormat { return }
        if engine.isRunning { engine.stop() }
        for p in keyboardPlayers + mousePlayers + cutscenePlayers { engine.disconnectNodeOutput(p) }
        if eqConnected {
            engine.disconnectNodeOutput(keyboardMixer)
            engine.disconnectNodeOutput(mouseMixer)
            engine.disconnectNodeOutput(cutsceneMixer)
            engine.disconnectNodeOutput(eq)
            engine.disconnectNodeOutput(masterMixer)
        }
        for p in keyboardPlayers { engine.connect(p, to: keyboardMixer, format: format) }
        for p in mousePlayers { engine.connect(p, to: mouseMixer, format: format) }
        for p in cutscenePlayers { engine.connect(p, to: cutsceneMixer, format: format) }
        engine.connect(keyboardMixer, to: eq, format: format)
        engine.connect(eq, to: masterMixer, format: format)
        engine.connect(mouseMixer, to: masterMixer, format: format)
        engine.connect(cutsceneMixer, to: masterMixer, format: format)
        engine.connect(masterMixer, to: engine.mainMixerNode, format: format)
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

    static func soundsBaseURLForCutscene() -> URL { soundsBaseURL() }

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
        let wavs = items.filter { ["wav", "caf", "m4a"].contains($0.pathExtension.lowercased()) }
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
                self.ranadBuffers = [:]
                if id == "ranad_ek" {
                    for (key, arr) in newBuffers where key.hasPrefix("note_") {
                        if let first = arr.first { self.ranadBuffers[key] = first }
                    }
                }
                self.currentPackKeyCount = count
                if previewAfterLoad { self.previewCurrentPack() }
                self.onStateChange?()
            }
        }
    }

    func setMousePack(_ id: String, previewAfterLoad: Bool = false) {
        guard Self.mousePackIds.contains(id) else { return }
        selectedMousePackId = id
        UserDefaults.standard.set(id, forKey: "selectedMousePackId")
        mouseSoundEnabled = true
        loadMousePack(id, previewAfterLoad: previewAfterLoad)
    }

    private func loadMousePack(_ id: String, previewAfterLoad: Bool = false) {
        mouseLoadToken += 1
        let token = mouseLoadToken
        let base = Self.soundsBaseURL().appendingPathComponent(id)
        queue.async { [weak self] in
            let (newBuffers, _) = Self.decodeFolder(base)
            let fmt = newBuffers.values.compactMap { $0.first?.format }.first
            DispatchQueue.main.async {
                guard let self = self, self.mouseLoadToken == token else { return }
                if let fmt = fmt, self.connectedFormat == nil { self.ensureConnected(format: fmt) }
                self.mouseBuffers = newBuffers
                self.mouseCursors = [:]
                if previewAfterLoad { self.previewMouse() }
                self.onStateChange?()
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
                if CutscenePlayer.shared.isPlaying {
                    CutscenePlayer.shared.stop(notify: true)
                    endCutscene(markSeen: false)
                }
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

    func play(kind: KeyKind, action: KeyAction, label: String, keyCode: UInt16? = nil) {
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
            let buf: AVAudioPCMBuffer?
            if self.selectedPackId == "ranad_ek", action == .press, kind == .letter, let code = keyCode {
                let bar = Self.ranadBar(for: code)
                let key = String(format: "note_%02d_soft", bar)
                buf = self.ranadBuffers[key] ?? self.buffers["letter_press"]?.first
            } else if Self.pitchedPackIds.contains(self.selectedPackId), kind == .letter, let arr = self.buffers["letter_\(actionStr)"], !arr.isEmpty, let code = keyCode {
                buf = arr[Self.noteIndex(for: code) % arr.count]
            } else {
                let key = "\(kindStr)_\(actionStr)"
                guard let arr = self.buffers[key], !arr.isEmpty else { return }
                if kind == .letter {
                    if action == .press { buf = arr[self.letterPressCursor % arr.count]; self.letterPressCursor += 1 }
                    else { buf = arr[self.letterReleaseCursor % arr.count]; self.letterReleaseCursor += 1 }
                } else {
                    buf = arr[0]
                }
            }
            guard let buf else { return }
            DispatchQueue.main.async { self.schedule(buf: buf, bus: .keyboard, volume: 1) }
        }
    }

    func playMouse(_ kind: MouseKind, action: KeyAction = .press) {
        guard mouseSoundEnabled, !isQuiet else { return }
        if action == .release && !playReleaseSounds { return }
        let now = CFAbsoluteTimeGetCurrent()
        if kind.isWheel {
            if now - lastWheelTime < 0.045 { return }
            lastWheelTime = now
        } else if action == .press {
            if now - lastMouseClickTime < 0.03 { return }
            lastMouseClickTime = now
            totalMouseCount += 1
        }
        let label = kind.isWheel ? "Wheel" : (kind == .right || kind == .other ? "Right" : "Click")
        DispatchQueue.main.async { [weak self] in self?.onPulse?(label, "mouse", action.rawValue) }
        queue.async { [weak self] in
            guard let self = self else { return }
            let keys = Self.mouseKeys(kind: kind, action: action)
            guard let key = keys.first(where: { (self.mouseBuffers[$0]?.isEmpty == false) }),
                  let arr = self.mouseBuffers[key], !arr.isEmpty else { return }
            let cursor = self.mouseCursors[key] ?? 0
            var pick = cursor % arr.count
            if arr.count > 1 && key == self.lastMouseKey { pick = (pick + 1) % arr.count }
            self.mouseCursors[key] = cursor + 1
            self.lastMouseKey = key
            let gain: Float = (kind == .other) ? 0.72 : 1
            let buf = arr[pick]
            DispatchQueue.main.async { self.schedule(buf: buf, bus: .mouse, volume: gain) }
        }
    }

    private static func mouseKeys(kind: MouseKind, action: KeyAction) -> [String] {
        let act = action.rawValue
        switch kind {
        case .left: return ["mouse_left_\(act)", "mouse_press", "mouse_left_press"]
        case .right: return ["mouse_right_\(act)", "mouse_press", "mouse_right_press"]
        case .other: return ["mouse_right_\(act)", "mouse_press"]
        case .wheelUp: return ["mouse_wheel_up", "mouse_wheel"]
        case .wheelDown: return ["mouse_wheel_down", "mouse_wheel"]
        }
    }

    private static func noteIndex(for code: UInt16) -> Int {
        // Physical key position only. The typed character is never stored.
        let order: [UInt16] = [0,1,2,3,5,4,38,40,37,41,39,42,12,13,14,15,17,16,32,34,31,35,33,30,6,7,8,9,11,45,46,43,47,44]
        if let idx = order.firstIndex(of: code) { return idx }
        return Int(code) % 12
    }

    private static func ranadBar(for code: UInt16) -> Int {
        return (noteIndex(for: code) % 14) + 1
    }

    private enum Bus { case keyboard, mouse, cutscene }

    private func schedule(buf: AVAudioPCMBuffer, bus: Bus, volume: Float = 1) {
        guard connectedFormat != nil, eqConnected else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { print("Audio engine not running: \(error)"); return }
        }
        let node: AVAudioPlayerNode
        switch bus {
        case .keyboard:
            node = keyboardPlayers[keyboardIndex % keyboardPlayers.count]
            keyboardIndex += 1
        case .mouse:
            node = mousePlayers[mouseIndex % mousePlayers.count]
            mouseIndex += 1
        case .cutscene:
            node = cutscenePlayers[cutsceneIndex % cutscenePlayers.count]
            cutsceneIndex += 1
        }
        node.stop()
        node.volume = max(0, min(1, volume))
        node.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !node.isPlaying { node.play() }
    }

    func playRanadBar(_ bar: Int, hard: Bool) {
        let key = String(format: "note_%02d_%@", max(1, min(14, bar)), hard ? "hard" : "soft")
        guard let buf = ranadBuffers[key] else { return }
        schedule(buf: buf, bus: .cutscene, volume: 1)
    }

    func playVoiceTake(_ take: String) {
        let url = Self.soundsBaseURL().appendingPathComponent("cutscene/voice_\(take).wav")
        guard let buf = Self.loadBuffer(url: url) else { return }
        if connectedFormat == nil { ensureConnected(format: buf.format) }
        schedule(buf: buf, bus: .cutscene, volume: 1)
    }

    func beginCutscene(replay: Bool) {
        guard ranadCutsceneEnabled || replay else { return }
        if isQuiet && !cutsceneActive { return }
        if muted || (autoQuietInCalls && callActive) { return }
        if selectedPackId != "ranad_ek" {
            setPack("ranad_ek", previewAfterLoad: false)
        }
        cutsceneActive = true
        savedAmbienceVolume = ambienceVolume
        ambiencePlayer?.setVolume(0, fadeDuration: 0.2)
        CutscenePlayer.shared.start(
            replay: replay,
            voiceEnabled: ranadVoiceEnabled,
            playNote: { [weak self] bar, hard in self?.playRanadBar(bar, hard: hard) },
            playVoice: { [weak self] take in self?.playVoiceTake(take) }
        )
        onStateChange?()
    }

    func endCutscene(markSeen: Bool = true) {
        cutsceneActive = false
        if markSeen { markCutsceneSeen() }
        ambienceVolume = savedAmbienceVolume
        syncAmbience()
        onStateChange?()
    }

    private func handleCutsceneEvent(_ payload: [String: Any]) {
        if (payload["phase"] as? String) == "end" {
            endCutscene(markSeen: true)
        }
        onCutscene?(payload)
    }

    var onCutscene: (([String: Any]) -> Void)?

    private var cutsceneArm: DispatchWorkItem?

    func requestCutsceneIfNeeded(userInitiated: Bool) {
        guard userInitiated, selectedPackId == "ranad_ek" else { return }
        let seen = UserDefaults.standard.bool(forKey: "ranadCutsceneSeen")
        guard !seen, ranadCutsceneEnabled else { return }
        if muted || (autoQuietInCalls && callActive) { return }
        cutsceneArm?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.selectedPackId == "ranad_ek" else { return }
            self.beginCutscene(replay: false)
        }
        cutsceneArm = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func markCutsceneSeen() {
        UserDefaults.standard.set(true, forKey: "ranadCutsceneSeen")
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
        let seq: [(Double, MouseKind)] = [(0.0,.left),(0.13,.right),(0.28,.wheelUp),(0.36,.wheelDown),(0.48,.left)]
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
    private var globalMouseUp: Any?
    private var globalScroll: Any?
    private var localMouseDown: Any?
    private var localMouseUp: Any?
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
            globalMouseDown = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { event in
                guard SoundEngine.shared.mouseSoundEnabled else { return }
                SoundEngine.shared.playMouse(Self.mouseKind(event), action: .press)
            }
            globalMouseUp = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp, .rightMouseUp, .otherMouseUp]) { event in
                guard SoundEngine.shared.mouseSoundEnabled else { return }
                SoundEngine.shared.playMouse(Self.mouseKind(event), action: .release)
            }
            globalScroll = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
                self?.handleScroll(event)
            }
        }
        // Mouse & wheel feedback inside Klaw itself works even without global listening.
        localMouseDown = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { event in
            guard SoundEngine.shared.mouseSoundEnabled else { return event }
            SoundEngine.shared.playMouse(Self.mouseKind(event), action: .press)
            return event
        }
        localMouseUp = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp, .rightMouseUp, .otherMouseUp]) { event in
            guard SoundEngine.shared.mouseSoundEnabled else { return event }
            SoundEngine.shared.playMouse(Self.mouseKind(event), action: .release)
            return event
        }
        localScroll = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            self?.handleScroll(event)
            return event
        }
    }

    private func handleScroll(_ event: NSEvent) {
        guard SoundEngine.shared.mouseSoundEnabled else { return }
        let dy = event.scrollingDeltaY
        if max(abs(event.scrollingDeltaX), abs(dy)) > 0.5 {
            SoundEngine.shared.playMouse(dy >= 0 ? .wheelUp : .wheelDown)
        }
    }

    private static func mouseKind(_ event: NSEvent) -> MouseKind {
        switch event.type {
        case .rightMouseDown, .rightMouseUp: return .right
        case .otherMouseDown, .otherMouseUp: return .other
        default: return .left
        }
    }

    func stop() {
        if let g = globalDown { NSEvent.removeMonitor(g); globalDown = nil }
        if let g = globalUp { NSEvent.removeMonitor(g); globalUp = nil }
        if let g = globalMouseDown { NSEvent.removeMonitor(g); globalMouseDown = nil }
        if let g = globalMouseUp { NSEvent.removeMonitor(g); globalMouseUp = nil }
        if let g = globalScroll { NSEvent.removeMonitor(g); globalScroll = nil }
        if let l = localDown { NSEvent.removeMonitor(l); localDown = nil }
        if let l = localUp { NSEvent.removeMonitor(l); localUp = nil }
        if let l = localMouseDown { NSEvent.removeMonitor(l); localMouseDown = nil }
        if let l = localMouseUp { NSEvent.removeMonitor(l); localMouseUp = nil }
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
        if code == 53 && CutscenePlayer.shared.isPlaying {
            CutscenePlayer.shared.skip()
            SoundEngine.shared.markCutsceneSeen()
            return
        }
        engine.play(kind: kind, action: action, label: labelFor(code: code, chars: chars), keyCode: code)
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
        engine.onCutscene = { [weak self] payload in
            self?.send(payload)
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
            let code = (body["keyCode"] as? NSNumber)?.uint16Value
            engine.play(kind: kind, action: action, label: label, keyCode: code)
        case "setPack":
            if let id = body["id"] as? String {
                let preview = (body["preview"] as? Bool) ?? false
                let user = (body["user"] as? Bool) ?? true
                if SoundEngine.mousePackIds.contains(id) {
                    engine.setMousePack(id, previewAfterLoad: preview)
                } else {
                    engine.setPack(id, previewAfterLoad: preview)
                    if id == "ranad_ek" && user {
                        engine.requestCutsceneIfNeeded(userInitiated: true)
                    }
                }
                pushState(); AppDelegate.shared?.updateStatusMenu()
            }
        case "replayCutscene":
            engine.beginCutscene(replay: true)
        case "skipCutscene":
            CutscenePlayer.shared.skip()
            engine.markCutsceneSeen()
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
                else if key == "ranadCutsceneEnabled" { if let v = body["value"] as? Bool { engine.ranadCutsceneEnabled = v } }
                else if key == "ranadVoiceEnabled" { if let v = body["value"] as? Bool { engine.ranadVoiceEnabled = v } }
                else if key == "effectLevel" { if let v = body["value"] as? Double { engine.effectLevel = max(0, min(1, v)) } }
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
            "selectedMousePackId": engine.selectedMousePackId,
            "volume": engine.volume,
            "tone": engine.tone,
            "globalListenEnabled": engine.globalListenEnabled,
            "playRepeatOnHold": engine.playRepeatOnHold,
            "playSpecialKeys": engine.playSpecialKeys,
            "playReleaseSounds": engine.playReleaseSounds,
            "mouseSoundEnabled": engine.mouseSoundEnabled,
            "mouseVolume": engine.mouseVolume,
            "autoQuietInCalls": engine.autoQuietInCalls,
            "ranadCutsceneEnabled": engine.ranadCutsceneEnabled,
            "ranadVoiceEnabled": engine.ranadVoiceEnabled,
            "effectLevel": engine.effectLevel,
            "cutsceneActive": engine.cutsceneActive,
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
        guard engine.windowVisible else { return }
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

        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 740, height: 500), configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        bridge.webView = webView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 740, height: 500),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Klaw"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = NSColor(srgbRed: 0.945, green: 0.929, blue: 0.890, alpha: 1.0)
        window.appearance = NSAppearance(named: .aqua)
        window.minSize = NSSize(width: 700, height: 470)
        window.center()
        window.contentView = webView
        window.setFrameAutosaveName("KlawMainWindowV32")
        migrateWindowIfNeeded(window)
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
            SoundEngine.shared.windowVisible = false
            if CutscenePlayer.shared.isPlaying {
                CutscenePlayer.shared.skip()
                SoundEngine.shared.markCutsceneSeen()
            }
        })
        return false
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        SoundEngine.shared.windowVisible = window.occlusionState.contains(.visible)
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
        SoundEngine.shared.windowVisible = true
    }

    func migrateWindowIfNeeded(_ window: NSWindow) {
        let key = "klawV32WindowMigrated"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        var frame = window.frame
        let screen = window.screen ?? NSScreen.main
        frame.size = NSSize(width: 740, height: 500)
        if let visible = screen?.visibleFrame {
            frame.origin.x = min(max(frame.origin.x, visible.minX), visible.maxX - frame.size.width)
            frame.origin.y = min(max(frame.origin.y, visible.minY), visible.maxY - frame.size.height)
        }
        window.setFrame(frame, display: true)
        UserDefaults.standard.set(true, forKey: key)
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
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 6.1, y: 6.4, width: 1.7, height: 5.4), xRadius: 0.85, yRadius: 0.85).fill()
            NSBezierPath(roundedRect: NSRect(x: 10.2, y: 6.4, width: 1.7, height: 5.4), xRadius: 0.85, yRadius: 0.85).fill()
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
            it.state = (pack.category == "mouse" ? pack.id == SoundEngine.shared.selectedMousePackId : pack.id == SoundEngine.shared.selectedPackId) ? .on : .off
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
        if SoundEngine.mousePackIds.contains(id) {
            SoundEngine.shared.setMousePack(id)
        } else {
            SoundEngine.shared.setPack(id)
            if id == "ranad_ek" { SoundEngine.shared.requestCutsceneIfNeeded(userInitiated: true) }
        }
        bridge.pushState(); updateStatusMenu()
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
