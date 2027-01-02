import AVFoundation
import Foundation

/// Plays the first-run ranad cutscene from the same synthesised ranad samples
/// used by the keyboard pack. The solo is an original Choed-idiom phrase.
final class CutscenePlayer {
    static let shared = CutscenePlayer()

    private(set) var isPlaying = false
    var onEvent: (([String: Any]) -> Void)?

    private var workItems: [DispatchWorkItem] = []
    private var voiceTake = "take2"

    static let defaultTake = "take2"
    static let takes = ["take1", "take2", "take3"]

    /// The keycap holds, then transforms. Voice starts after the banner.
    /// Take 2 is about 3.1 s, so the solo waits until 5.8 s.
    static let soloStart = 5.8

    func chooseTake(replay: Bool) -> String {
        if !replay { return Self.defaultTake }
        let others = Self.takes.filter { $0 != voiceTake }
        voiceTake = others.randomElement() ?? Self.defaultTake
        return voiceTake
    }

    func start(replay: Bool, voiceEnabled: Bool, playNote: @escaping (Int, Bool) -> Void, playVoice: @escaping (String) -> Void) {
        stop(notify: false)
        isPlaying = true
        let take = chooseTake(replay: replay)
        emit(["type": "cutscene", "phase": "start", "take": take, "voice": voiceEnabled])

        schedule(0.85) { [weak self] in self?.emit(["type": "cutscene", "phase": "flash"]) }
        schedule(1.20) { [weak self] in self?.emit(["type": "cutscene", "phase": "banner"]) }
        schedule(2.40) { [weak self] in
            self?.emit(["type": "cutscene", "phase": "cutin", "caption": "เรียกข้างั้นเหรอ"])
            if voiceEnabled { playVoice(take) }
        }
        schedule(Self.soloStart) { [weak self] in self?.emit(["type": "cutscene", "phase": "solo"]) }

        let solo = Self.loadSolo()
        var combo = 0
        for event in solo {
            combo += 1
            let hit = combo
            let when = Self.soloStart + event.t
            schedule(when) { [weak self] in
                playNote(event.bar, event.hard)
                self?.emit([
                    "type": "cutscene",
                    "phase": "note",
                    "bar": event.bar,
                    "hard": event.hard,
                    "combo": hit
                ])
            }
        }
        let last = solo.last?.t ?? 7.0
        let climaxAt = Self.soloStart + max(0, last - 0.85)
        schedule(climaxAt) { [weak self] in
            self?.emit(["type": "cutscene", "phase": "climax"])
        }
        let finishAt = Self.soloStart + last + 0.35
        schedule(finishAt) { [weak self] in
            playNote(8, true)
            playNote(1, true)
            self?.emit(["type": "cutscene", "phase": "finish", "combo": solo.count + 2])
        }
        schedule(finishAt + 2.3) { [weak self] in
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
