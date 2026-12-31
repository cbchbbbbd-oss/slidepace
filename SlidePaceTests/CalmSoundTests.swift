import AVFoundation
import XCTest
@testable import SlidePace

/// The noise by itself is proved at full length on the laptop (windows/test/calm.mjs). Here: that the iPad gives the very same samples, and what plays them.
@MainActor
final class CalmSoundTests: XCTestCase {
    /// Seed 7, twelve seconds: the samples at these places, the left ear first. The laptop's test reads both from here.
    let places = [0, 1, 777, 32000, 200001, 383999]
    let same: [(String, [Double])] = [
        ("rain", [-0.01516032, 0.00900240, -0.00814195, -0.01382358, -0.02958033, -0.00642804, 0.03318088, 0.01790993, 0.00205871, -0.00059794, 0.00225141, 0.01351591]),
        ("brown", [-0.03750688, -0.04275063, -0.09405247, 0.03384876, -0.02194775, -0.03406270, -0.05010094, -0.05254020, 0.03567566, -0.03771954, 0.00100512, -0.05796004]),
        ("sea", [-0.04470419, -0.05041948, -0.05049653, 0.02449243, 0.00987794, -0.03949487, -0.00503308, -0.01694395, 0.02657813, -0.02131014, -0.00317183, -0.02021408]),
        ("cabin", [-0.08841656, -0.09677891, -0.09417508, 0.00493381, 0.01613927, -0.08175409, -0.00266498, -0.01471400, 0.07213350, -0.02899406, -0.01608309, -0.02320432]),
        ("wind", [0.01501123, -0.00873894, -0.00277333, 0.01301799, -0.01459276, -0.00297953, 0.01346044, 0.02076418, -0.00540305, 0.00672309, 0.02032539, 0.02241932])
    ]

    func testTheLaptopAndTheIPadGiveTheSameSamples() throws {
        XCTAssertEqual(same.map(\.0), CalmNoise.Kind.allCases.map(\.rawValue))
        for (name, want) in same {
            let sides = CalmNoise.loop(try XCTUnwrap(CalmNoise.Kind(rawValue: name)), seed: 7, seconds: 12)
            let have = sides.flatMap { side in places.map { Double(side[$0]) } }
            for (h, w) in zip(have, want) { XCTAssertEqual(h, w, accuracy: 1e-6, name) }
        }
    }

    func testLevelMiddleAndSeam() {
        for kind in CalmNoise.Kind.allCases {
            for side in CalmNoise.loop(kind, seed: 3, seconds: 12) {
                XCTAssertLessThanOrEqual(side.map(abs).max() ?? 1, Float(pow(10, -14.0 / 20)), kind.rawValue)
                XCTAssertEqual(side.reduce(0.0) { $0 + Double($1) } / Double(side.count), 0, accuracy: 1e-6, kind.rawValue)
                let steps = zip(side, side.dropFirst()).map { abs(Double($1) - Double($0)) }
                XCTAssertLessThanOrEqual(abs(Double(side[0]) - Double(side[side.count - 1])), steps.max() ?? 0, kind.rawValue)
            }
        }
        XCTAssertGreaterThan(CalmNoise.length, 60)
    }

    func testTheWaveIsOneThatThePlayerTakes() throws {
        let sides = CalmNoise.loop(.brown, seed: 3, seconds: 12)
        let wave = CalmNoise.wave(sides)
        XCTAssertEqual(wave.count, 44 + sides[0].count * 4)
        let p = try AVAudioPlayer(data: wave)
        XCTAssertEqual(p.duration, 12, accuracy: 0.001)
        XCTAssertEqual(p.numberOfChannels, 2)
        XCTAssertEqual(p.format.sampleRate, Double(CalmNoise.rate))
    }

    func testOneAtATimeAndNothingIsLeft() async throws {
        let calm = CalmSound.shared
        XCTAssertNil(calm.kind)
        XCTAssertNil(calm.player)
        calm.play(.rain, volume: 0.5)
        XCTAssertEqual(calm.kind, .rain)
        XCTAssertEqual(calm.strength, 0.25, accuracy: 0.001)
        calm.soften(true)
        XCTAssertEqual(calm.strength, 0.25 * Float(CalmSound.softer), accuracy: 0.001)
        calm.play(.rain, volume: 7)
        XCTAssertEqual(calm.strength, Float(CalmSound.softer), accuracy: 0.001)
        calm.soften(false)
        XCTAssertEqual(calm.strength, 1, accuracy: 0.001)
        for _ in 0..<600 where calm.player == nil { try await Task.sleep(for: .seconds(0.1)) }
        let first = try XCTUnwrap(calm.player)
        XCTAssertEqual(first.numberOfLoops, -1)
        XCTAssertEqual(first.duration, CalmNoise.length, accuracy: 0.001)
        // stopped while the next one is still being made: it never comes
        calm.play(.sea)
        XCTAssertNil(calm.player)
        await calm.stop()?.value
        XCTAssertFalse(first.isPlaying)
        XCTAssertNil(calm.kind)
        XCTAssertNil(calm.player)
    }
}
