import AVFoundation
import Combine

enum AudioSessionManager {
    /// Playback category so the timer can sound (and float) while other apps are in front.
    /// Mixes with other audio, so a lecture recording or music keeps playing.
    static func activate() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? s.setActive(true)
    }

    static func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }
}

@MainActor
final class SoundPlayer: ObservableObject {
    static let shared = SoundPlayer()

    @Published private(set) var lastPlayed = ""
    @Published private(set) var playCount = 0

    private var players: [SoundOption: AVAudioPlayer] = [:]

    static func url(for option: SoundOption) -> URL? {
        guard let file = option.fileName else { return nil }
        let name = (file as NSString).deletingPathExtension
        return Bundle.main.url(forResource: name, withExtension: "wav")
    }

    /// The bell at the end of a countdown: three strikes, like a school bell heard from the desk.
    nonisolated static let bellFile = "bell.wav"
    private lazy var bell: AVAudioPlayer? = Bundle.main.url(forResource: "bell", withExtension: "wav").flatMap { try? AVAudioPlayer(contentsOf: $0) }

    func ring() {
        lastPlayed = "bell"
        guard let bell else { return }
        AudioSessionManager.activate()
        bell.currentTime = 0
        bell.play()
        playCount += 1
        letGo(bell)
    }

    func stopRinging() { if bell?.isPlaying == true { bell?.setVolume(0, fadeDuration: 0.4); DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.bell?.stop(); self?.bell?.volume = 1 } } }

    func player(for option: SoundOption) -> AVAudioPlayer? {
        if let p = players[option] { return p }
        guard let url = SoundPlayer.url(for: option), let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.prepareToPlay()
        players[option] = p
        return p
    }

    func play(_ option: SoundOption) {
        lastPlayed = option.rawValue
        guard option != .none, let p = player(for: option) else { return }
        AudioSessionManager.activate()
        p.currentTime = 0
        p.play()
        playCount += 1
        letGo(p)
    }

    /// A player that has finished still holds on to the speakers until it is stopped.
    private func letGo(_ p: AVAudioPlayer) {
        DispatchQueue.main.asyncAfter(deadline: .now() + p.duration + 0.5) { if !p.isPlaying { p.stop() } }
    }
}
