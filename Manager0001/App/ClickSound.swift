import AVFoundation
import Foundation

/// Optional mouse-click sound for buttons. The click is synthesised here from a few milliseconds
/// of decaying noise; nothing is sampled from any game. Off by default.
enum ClickSound {
    static let settingKey = "clickSound"
    private static var player: AVAudioPlayer?

    static func play() {
        guard UserDefaults.standard.bool(forKey: settingKey) else { return }
        if player == nil {
            player = try? AVAudioPlayer(data: wave())
            player?.volume = 0.5
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        }
        player?.currentTime = 0
        player?.play()
    }

    /// 16-bit mono WAV: a 6 ms burst that falls away quickly.
    private static func wave() -> Data {
        let sampleRate = 22_050
        let count = sampleRate * 6 / 1000
        var samples = [Int16]()
        var seed: UInt32 = 0x2001
        for i in 0..<count {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Double(Int32(bitPattern: seed) >> 16) / 32_768.0
            let envelope = pow(1.0 - Double(i) / Double(count), 3)
            samples.append(Int16(max(-1, min(1, noise * envelope)) * 20_000))
        }
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let byteCount = UInt32(samples.count * 2)
        data.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36) + byteCount)
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))
        append(UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        append(byteCount)
        for sample in samples { append(sample) }
        return data
    }
}
