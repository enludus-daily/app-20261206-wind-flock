import AVFoundation

/// 効果音（端末の中で作る。録音したファイルは持たない）。
/// 高い空：風を置くヒュッ、向きを回すシュッ、群れを放す羽ばたき、雷のゴロッ、鷹の鋭い声、迷い鳥を拾うチチッ、
/// 休み場に着く水音とさえずり、はぐれる下がる音、旅の終わりの 5 音。消音スイッチに従い、ほかのアプリの音と混ぜる（.ambient）
@MainActor
final class Sound {
    static let shared = Sound()

    enum Cue: Hashable { case tap, place, turn, remove, bump, launch, thunder, hawk, pick, merge, arrive, miss, perfect, journey }

    static func play(_ cue: Cue, on: Bool) { shared.play(cue, on: on) }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var prepared = false
    private let rate = 44_100.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)

    /// 音量の段階：置く 0.3・放す 0.4・拾う 0.45・着く 0.5・雷と鷹 0.6・完璧と旅の終わり 0.75
    private func volume(_ cue: Cue) -> Float {
        switch cue {
        case .tap, .turn, .remove, .bump: 0.28
        case .place: 0.32
        case .launch: 0.4
        case .pick, .merge: 0.45
        case .arrive, .miss: 0.5
        case .thunder, .hawk: 0.6
        case .perfect, .journey: 0.75
        }
    }

    private func prepare() -> Bool {
        if prepared { return engine.isRunning || ((try? engine.start()) != nil) }
        guard let format else { return false }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        prepared = true
        return (try? engine.start()) != nil
    }

    func play(_ cue: Cue, on: Bool) {
        guard on, prepare(), engine.isRunning else { return }
        let buffer: AVAudioPCMBuffer
        if let b = buffers[cue] {
            buffer = b
        } else {
            guard let b = make(cue) else { return }
            buffers[cue] = b
            buffer = b
        }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.volume = volume(cue)
        player.scheduleBuffer(buffer, at: nil, options: [])
        player.play()
    }

    private struct Tone {
        var freq: Double
        var amp: Double
        var decay: Double
        var delay: Double = 0
        var glide: Double? = nil
    }

    private func make(_ cue: Cue) -> AVAudioPCMBuffer? {
        switch cue {
        case .tap:
            return render(0.07, noise: 0.02, noiseDecay: 120, tones: [Tone(freq: 880, amp: 0.1, decay: 70)])
        case .place:
            // 風のヒュッ（上がる息）
            return render(0.22, noise: 0.09, noiseDecay: 14, tones: [Tone(freq: 700, amp: 0.06, decay: 18, glide: 1400)])
        case .turn:
            return render(0.14, noise: 0.06, noiseDecay: 25, tones: [Tone(freq: 1100, amp: 0.05, decay: 30, glide: 800)])
        case .remove:
            return render(0.16, noise: 0.05, noiseDecay: 20, tones: [Tone(freq: 900, amp: 0.05, decay: 25, glide: 450)])
        case .bump:
            return render(0.1, noise: 0.03, noiseDecay: 60, tones: [Tone(freq: 240, amp: 0.13, decay: 45)])
        case .launch:
            // 羽ばたき（雑音の 4 拍）
            return render(0.6, noise: 0, tones: (0..<4).map { Tone(freq: 160, amp: 0.1, decay: 40, delay: Double($0) * 0.12) }, flutter: true)
        case .thunder:
            return render(0.9, noise: 0.16, noiseDecay: 4, tones: [Tone(freq: 70, amp: 0.18, decay: 3.5, glide: 45)])
        case .hawk:
            // 鷹のピーッ（下がる高い声）
            return render(0.55, noise: 0.01, noiseDecay: 30, tones: [Tone(freq: 2600, amp: 0.09, decay: 4, glide: 1700), Tone(freq: 5200, amp: 0.02, decay: 5, glide: 3400)])
        case .pick:
            // チチッ
            return render(0.3, noise: 0, tones: [Tone(freq: 3100, amp: 0.07, decay: 40), Tone(freq: 3500, amp: 0.07, decay: 40, delay: 0.09)])
        case .merge:
            // 群れがまとまる：上がる 2 音のさえずり
            return render(0.35, noise: 0, tones: [Tone(freq: 1760, amp: 0.07, decay: 18), Tone(freq: 2349, amp: 0.07, decay: 18, delay: 0.08)])
        case .arrive:
            // 水におりるポチャ＋さえずり
            return render(0.5, noise: 0.03, noiseDecay: 30, tones: [Tone(freq: 520, amp: 0.12, decay: 18, glide: 900), Tone(freq: 2900, amp: 0.05, decay: 20, delay: 0.16)])
        case .miss:
            return render(0.6, noise: 0, tones: [Tone(freq: 494, amp: 0.1, decay: 5, glide: 330)])
        case .perfect:
            let notes = [784.0, 988.0, 1175.0, 1568.0]
            return render(1.3, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.1, decay: 3, delay: Double(i) * 0.1) })
        case .journey:
            // 旅の終わり：上がっていく 5 音
            let notes = [523.0, 659.0, 784.0, 1047.0, 1319.0]
            return render(2.0, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.1, decay: 2.2, delay: Double(i) * 0.16) })
        }
    }

    private func render(_ seconds: Double, noise: Double, noiseDecay: Double = 60, tones: [Tone], flutter: Bool = false) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let frames = AVAudioFrameCount(seconds * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var rng = SeededRandom(seed: 27)
        var phases = Array(repeating: 0.0, count: tones.count)
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            var v = 0.0
            for (k, p) in tones.enumerated() where t >= p.delay {
                let local = t - p.delay
                var f = p.freq
                if let to = p.glide {
                    let x = min(1, local / max(0.01, seconds - p.delay))
                    f = p.freq + (to - p.freq) * x
                }
                phases[k] += 2 * .pi * f / rate
                let attack = min(1, local / 0.003)
                v += sin(phases[k]) * p.amp * exp(-local * p.decay) * attack
            }
            if noise > 0 {
                v += (rng.double() * 2 - 1) * noise * exp(-t * noiseDecay)
            }
            if flutter {
                // 羽ばたき：0.12 秒ごとに雑音の山
                let beat = t.truncatingRemainder(dividingBy: 0.12)
                v += (rng.double() * 2 - 1) * 0.12 * exp(-beat * 45) * max(0, 1 - t / 0.6)
            }
            let tail = min(1, (seconds - t) / 0.01)
            data[i] = Float(max(-1, min(1, v * tail)))
        }
        return buffer
    }
}
