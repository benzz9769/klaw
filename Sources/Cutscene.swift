import AVFoundation
import Foundation

/// Plays the first-run ranad cutscene from the same synthesised ranad samples
/// used by the keyboard pack. The solo is an original Choed-idiom phrase.
final class CutscenePlayer {
    static let shared = CutscenePlayer()

    private(set) var isPlaying = false
    var onEvent: (([String: Any]) -> Void)?

    private var workItems: [DispatchWorkItem] = []
    private var startedAt: CFTimeInterval = 0
    private var voiceTake = "take2"

    static let defaultTake = "take2"
    static let takes = ["take1", "take2", "take3"]

    func chooseTake(replay: Bool) -> String {
        if !replay { return Self.defaultTake }
        let others = Self.takes.filter { $0 != voiceTake }
        voiceTake = others.randomElement() ?? Self.defaultTake
        return voiceTake
    }

    func start(replay: Bool, voiceEnabled: Bool, playNote: @escaping (Int, Bool) -> Void, playVoice: @escaping (String) -> Void) {
        stop(notify: false)
        isPlaying = true
        startedAt = CFAbsoluteTimeGetCurrent()
        let take = chooseTake(replay: replay)
        emit(["type": "cutscene", "phase": "start", "take": take, "voice": voiceEnabled])

        schedule(0.0) { [weak self] in self?.emit(["type": "cutscene", "phase": "open"]) }
        schedule(1.0) { [weak self] in
            self?.emit(["type": "cutscene", "phase": "speed"])
            playNote(8, true)
        }
        schedule(2.0) { [weak self] in
            self?.emit(["type": "cutscene", "phase": "arrive", "caption": "เรียกข้างั้นเหรอ"])
            if voiceEnabled { playVoice(take) }
        }
        schedule(4.0) { [weak self] in self?.emit(["type": "cutscene", "phase": "solo"]) }

        let solo = Self.loadSolo()
        for event in solo {
            let when = 4.0 + event.t
            schedule(when) { [weak self] in
                playNote(event.bar, event.hard)
                self?.emit(["type": "cutscene", "phase": "note", "bar": event.bar, "hard": event.hard])
            }
        }
        let soloEnd = 4.0 + (solo.last?.t ?? 9.0) + 0.45
        schedule(soloEnd) { [weak self] in
            playNote(8, true)
            playNote(1, true)
            self?.emit(["type": "cutscene", "phase": "finale"])
        }
        schedule(soloEnd + 1.6) { [weak self] in
            self?.finish(skipped: false)
        }
    }

    func skip() {
        guard isPlaying else { return }
        finish(skipped: true)
    }

    func stop(notify: Bool) {
        workItems.forEach { $0.cancel() }
        workItems.removeAll()
        let was = isPlaying
        isPlaying = false
        if notify && was {
            emit(["type": "cutscene", "phase": "end", "skipped": true])
        }
    }

    private func finish(skipped: Bool) {
        workItems.forEach { $0.cancel() }
        workItems.removeAll()
        isPlaying = false
        emit(["type": "cutscene", "phase": "end", "skipped": skipped])
    }

    private func schedule(_ delay: Double, _ block: @escaping () -> Void) {
        let item = DispatchWorkItem(block: block)
        workItems.append(item)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func emit(_ payload: [String: Any]) {
        onEvent?(payload)
    }

    private struct SoloEvent {
        let t: Double
        let bar: Int
        let hard: Bool
    }

    private static func loadSolo() -> [SoloEvent] {
        let url = SoundEngine.soundsBaseURLForCutscene().appendingPathComponent("cutscene/ranad_choed_solo.json")
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let events = obj["events"] as? [[String: Any]] else { return [] }
        return events.compactMap { item in
            guard let t = item["t"] as? Double, let bar = item["bar"] as? Int else { return nil }
            return SoloEvent(t: t, bar: bar, hard: (item["hard"] as? Bool) ?? false)
        }
    }
}
