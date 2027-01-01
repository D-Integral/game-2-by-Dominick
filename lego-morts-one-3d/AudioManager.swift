//
//  AudioManager.swift
//  lego-morts-one-3d
//
//  Background music plus spoken lines for the TV and GLYTCHER.
//

import AVFoundation
import Foundation

final class AudioManager: NSObject {

    static let shared = AudioManager()

    private let speech = AVSpeechSynthesizer()
    private var musicPlayer: AVAudioPlayer?
    private var started = false

    private override init() {
        super.init()
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: GameSettings.changed, object: nil)
    }

    func startMusic() {
        started = true
        applyMusicSettings()
    }

    func stopMusic() {
        started = false
        musicPlayer?.stop()
    }

    func pauseMusic() {
        musicPlayer?.pause()
    }

    func resumeMusic() {
        guard started else { return }
        applyMusicSettings()
    }

    func speakTV() {
        speak(L10n.tr("speech.tv"), voiceHint: "female")
    }

    func speakGlytcher() {
        speak(L10n.tr("speech.glytcher"), voiceHint: "male")
    }

    func stopSpeech() {
        speech.stopSpeaking(at: .immediate)
    }

    @objc private func settingsChanged() {
        applyMusicSettings()
    }

    private func applyMusicSettings() {
        guard started, GameSettings.musicOn, GameSettings.musicVolume > 0.01 else {
            musicPlayer?.pause()
            return
        }
        if musicPlayer == nil {
            musicPlayer = try? AVAudioPlayer(data: Self.makeMusicData())
            musicPlayer?.numberOfLoops = -1
            musicPlayer?.prepareToPlay()
        }
        musicPlayer?.volume = GameSettings.musicVolume
        if musicPlayer?.isPlaying != true {
            musicPlayer?.play()
        }
    }

    private func speak(_ text: String, voiceHint: String) {
        speech.stopSpeaking(at: .immediate)
        let utter = AVSpeechUtterance(string: text)
        let lang = GameSettings.language == "fr" ? "fr-FR" : "en-US"
        utter.voice = AVSpeechSynthesisVoice(language: lang)
        utter.rate = voiceHint == "male" ? 0.42 : 0.48
        utter.pitchMultiplier = voiceHint == "male" ? 0.55 : 1.05
        utter.volume = 1
        speech.speak(utter)
    }

    /// A short dark loop built from low tones, so the game has music without extra files.
    private static func makeMusicData() -> Data {
        let sampleRate = 22050
        let seconds = 8
        let count = sampleRate * seconds
        var samples = [Int16](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let drone = sin(2 * .pi * 55 * t) * 0.22
            let fifth = sin(2 * .pi * 82.5 * t) * 0.12
            let pulse = sin(2 * .pi * 0.25 * t) * 0.5 + 0.5
            let high = sin(2 * .pi * 220 * t) * 0.04 * pulse
            let value = max(-1, min(1, drone + fifth + high))
            samples[i] = Int16(value * 18000)
        }
        return wavData(samples: samples, sampleRate: sampleRate)
    }

    private static func wavData(samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        func append(_ value: UInt32) {
            var v = value.littleEndian
            data.append(Data(bytes: &v, count: 4))
        }
        func append16(_ value: UInt16) {
            var v = value.littleEndian
            data.append(Data(bytes: &v, count: 2))
        }
        let dataSize = UInt32(samples.count * 2)
        data.append(contentsOf: Array("RIFF".utf8))
        append(36 + dataSize)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        append(16)
        append16(1)
        append16(1)
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append16(2)
        append16(16)
        data.append(contentsOf: Array("data".utf8))
        append(dataSize)
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }
}
