import AVFoundation

/// 効果音（端末の中で作る。録音したファイルは持たない）。
/// 南の島の昼：なぞるポツ、自転車のベル、手紙を入れるコトン＋鈴、速達の高い鈴、小包のドスン、
/// 速達が間に合わないブー、橋がかかる上がる 4 音、日暮れの低い鐘、全部届いたときのファンファーレ。
/// 消音スイッチに従い、ほかのアプリの音と混ぜる（.ambient）
@MainActor
final class SoundBox {
    static let shared = SoundBox()

    enum Cue: Hashable {
        case tick, start, letter, express, parcel, pickup, late, bridge, sunset, perfect, gift, tap
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var prepared = false
    private let rate = 44_100.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)

    /// 音量の段階：なぞる 0.2・押す 0.3・配達 0.6・知らせ 0.7・お祝い 0.8
    private func volume(_ cue: Cue) -> Float {
        switch cue {
        case .tick: 0.2
        case .tap: 0.3
        case .letter, .express, .parcel, .pickup: 0.6
        case .start, .late, .sunset: 0.7
        case .bridge, .perfect, .gift: 0.8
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
        case .tick:
            // 砂を踏むポツ
            return render(0.05, noise: 0.12, noiseDecay: 160, tones: [Tone(freq: 1300, amp: 0.1, decay: 120)])
        case .tap:
            return render(0.08, noise: 0.05, noiseDecay: 120, tones: [Tone(freq: 880, amp: 0.2, decay: 60, glide: 1100)])
        case .start:
            // 自転車のベル（チリリン）
            return render(0.9, noise: 0, tones: [0.0, 0.07, 0.14].flatMap { d in [Tone(freq: 2637, amp: 0.18, decay: 9, delay: d), Tone(freq: 3951, amp: 0.06, decay: 12, delay: d)] })
        case .letter:
            // ポストにコトン＋小さな鈴
            return render(0.7, noise: 0.15, noiseDecay: 60, tones: [Tone(freq: 220, amp: 0.25, decay: 30), Tone(freq: 1760, amp: 0.2, decay: 6, delay: 0.06), Tone(freq: 2637, amp: 0.12, decay: 6, delay: 0.12)])
        case .express:
            return render(0.8, noise: 0.1, noiseDecay: 60, tones: [Tone(freq: 2093, amp: 0.22, decay: 6), Tone(freq: 2637, amp: 0.22, decay: 6, delay: 0.08), Tone(freq: 3136, amp: 0.2, decay: 5, delay: 0.16)])
        case .parcel:
            // 小包を置くドスン＋鈴
            return render(0.7, noise: 0.3, noiseDecay: 30, tones: [Tone(freq: 110, amp: 0.4, decay: 14, glide: 80), Tone(freq: 1568, amp: 0.18, decay: 6, delay: 0.1)])
        case .pickup:
            return render(0.4, noise: 0.2, noiseDecay: 25, tones: [Tone(freq: 160, amp: 0.3, decay: 12, glide: 240)])
        case .late:
            // 留守のブー（低く下がる）
            return render(0.5, noise: 0.05, noiseDecay: 40, tones: [Tone(freq: 220, amp: 0.25, decay: 5, glide: 160), Tone(freq: 233, amp: 0.15, decay: 5, glide: 170)])
        case .bridge:
            let notes = [784.0, 988.0, 1175.0, 1568.0]
            return render(1.4, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.2, decay: 3.5, delay: Double(i) * 0.12) })
        case .sunset:
            // 遠くの鐘
            return render(1.6, noise: 0, tones: [Tone(freq: 392, amp: 0.3, decay: 2), Tone(freq: 784, amp: 0.1, decay: 3), Tone(freq: 1175, amp: 0.05, decay: 4)])
        case .perfect:
            let notes = [1047.0, 1319.0, 1568.0, 2093.0, 1568.0, 2093.0]
            return render(1.6, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.18, decay: 3.5, delay: Double(i) * 0.1) })
        case .gift:
            return render(1.0, noise: 0, tones: [Tone(freq: 1319, amp: 0.2, decay: 4), Tone(freq: 1760, amp: 0.2, decay: 4, delay: 0.1), Tone(freq: 2637, amp: 0.1, decay: 5, delay: 0.2)])
        }
    }

    private func render(_ seconds: Double, noise: Double, noiseDecay: Double = 60, tones: [Tone]) -> AVAudioPCMBuffer? {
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
                v += ((Double(rng.next() >> 11) / Double(1 << 53)) * 2 - 1) * noise * exp(-t * noiseDecay)
            }
            let tail = min(1, (seconds - t) / 0.01)
            data[i] = Float(max(-1, min(1, v * tail)))
        }
        return buffer
    }
}
