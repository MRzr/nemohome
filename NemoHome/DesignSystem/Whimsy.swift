import SwiftUI
import AVFoundation
import UIKit

/// The playful bits: a sea background with rising bubbles, a swimming Nemo, little bursts
/// when something gets ticked off and cheerful words. Everything calms down with Reduce Motion.
enum Whimsy {
    static let cheers = ["🎉", "✨", "🐠", "🫧", "🌟", "💪", "🥳", "🐚"]

    /// A cheerful emoji for a completion toast.
    static func cheer() -> String { cheers.randomElement() ?? "🎉" }

    /// A little line for the greeting card, the same all day.
    static func lineOfTheDay(_ day: Int) -> String {
        let lines = [
            "Ploutvičky nahoru, jde se na to!",
            "Malé krůčky, velké vlny. 🌊",
            "Dneska to zvládneš levou ploutví.",
            "Kdo plave, ten doplave. 🐠",
            "Bublinky štěstí na cestu! 🫧",
            "I malá rybka udělá velké šplouchnutí.",
            "Hezký den v našem akvárku! 🐚",
        ]
        return lines[((day % lines.count) + lines.count) % lines.count]
    }

    static let emptyDone = ["Všechno hotovo! Nemo si jde zaplavat 🫧", "Hotovo! Čas na lenošení v sasance 🪸",
                            "Nic nečeká. Plav si v klidu 🐠"]
}

// MARK: - Sea background

/// The colours of the time of day with slowly rising bubbles.
struct SeaBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    private func glow(_ color: Color, at center: UnitPoint) -> some View {
        RadialGradient(colors: [color, color.opacity(0)], center: center, startRadius: 0, endRadius: 280)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.backgroundTop, Theme.backgroundBottom], startPoint: .top, endPoint: .bottom)
            // Soft patches of light, so the glass cards have something to let through.
            glow(Theme.peach.opacity(scheme == .dark ? 0.16 : 0.5), at: UnitPoint(x: 0.95, y: 0.2))
            glow(Theme.sea.opacity(scheme == .dark ? 0.2 : 0.22), at: UnitPoint(x: 0, y: 0.55))
            glow(Theme.accent.opacity(scheme == .dark ? 0.12 : 0.16), at: UnitPoint(x: 1, y: 0.92))
            if reduceMotion {
                bubbleLayer(time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                    bubbleLayer(time: context.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .refreshesClock()
    }

    private func bubbleLayer(time: Double) -> some View {
        let poppedBubbles = BubbleField.shared.popped
        let now = Date().timeIntervalSinceReferenceDate
        return Canvas { context, size in
            for (index, bubble) in BubbleField.bubbles.enumerated() {
                let state = BubbleField.state(of: bubble, at: time, in: size)
                if let popped = poppedBubbles[index], popped.cycle == state.cycle {
                    // Popped: a quick ring and a few droplets, then nothing until it comes round again.
                    let age = now - popped.time
                    guard age < 0.4 else { continue }
                    let t = age / 0.4
                    let r = popped.rect.width / 2 * (1 + t * 1.6)
                    let center = CGPoint(x: popped.rect.midX, y: popped.rect.midY)
                    context.opacity = 0.7 * (1 - t)
                    context.stroke(Circle().path(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                                   with: .color(Theme.sea), lineWidth: 1.5)
                    for k in 0..<6 {
                        let angle = Double(k) / 6 * 2 * .pi
                        let d = r * 1.25
                        let dot = CGRect(x: center.x + cos(angle) * d - 1.5, y: center.y + sin(angle) * d - 1.5,
                                         width: 3, height: 3)
                        context.fill(Circle().path(in: dot), with: .color(Theme.sea))
                    }
                    continue
                }
                let rect = state.rect
                context.opacity = 0.35 * state.fade
                context.fill(Circle().path(in: rect), with: .color(Theme.sea.opacity(0.08)))
                context.stroke(Circle().path(in: rect), with: .color(Theme.sea.opacity(0.6)), lineWidth: 1.4)
                let shine = CGRect(x: rect.minX + rect.width * 0.25, y: rect.minY + rect.height * 0.2,
                                   width: rect.width * 0.25, height: rect.height * 0.25)
                context.fill(Circle().path(in: shine), with: .color(.white.opacity(0.8)))
            }
        }
    }
}

/// The background bubbles can be popped: a tap anywhere on the screen near a bubble pops it,
/// with a little "blup" sound (quiet when the ringer is off) and a light tap of the phone.
@MainActor
@Observable
final class BubbleField {
    static let shared = BubbleField()

    struct Bubble: Sendable { let x: Double; let size: Double; let speed: Double; let delay: Double }
    struct Popped: Sendable { let cycle: Int; let time: Double; let rect: CGRect }

    nonisolated static let bubbles: [Bubble] = (0..<14).map { i in
        let r = Double((i * 7919) % 100) / 100
        let s = Double((i * 104_729) % 100) / 100
        return Bubble(x: (Double(i) + r) / 14, size: 16 + 30 * s, speed: 20 + 24 * r, delay: 40 * s)
    }

    /// Bubble index → the round it was popped in (it comes back on the next round).
    private(set) var popped: [Int: Popped] = [:]
    private(set) var pops = 0

    /// Where a bubble is at `time` on a background of `size`, and which round it's on.
    nonisolated static func state(of bubble: Bubble, at time: Double, in size: CGSize) -> (rect: CGRect, fade: Double, cycle: Int) {
        let travel = size.height + 60
        let raw = (time + bubble.delay) / bubble.speed
        let progress = raw.truncatingRemainder(dividingBy: 1)
        let y = size.height + 30 - progress * travel
        let wobble = sin((time + bubble.delay) * 1.3) * 8
        let rect = CGRect(x: bubble.x * size.width + wobble, y: y, width: bubble.size, height: bubble.size)
        let fade = min(1, progress * 4) * min(1, (1 - progress) * 3)
        return (rect, fade, Int(raw.rounded(.down)))
    }

    /// A tap at `point` (screen coordinates). Pops the nearest visible bubble within reach.
    func tap(at point: CGPoint, reduceMotion: Bool) {
        let size = Self.screenSize
        let now = Date().timeIntervalSinceReferenceDate
        let time = reduceMotion ? 0 : now
        var best: (index: Int, distance: Double, rect: CGRect, cycle: Int)?
        for (index, bubble) in Self.bubbles.enumerated() {
            let state = Self.state(of: bubble, at: time, in: size)
            guard state.fade > 0.2, popped[index]?.cycle != state.cycle else { continue }
            let distance = hypot(point.x - state.rect.midX, point.y - state.rect.midY)
            // Small bubbles get a generous finger-sized target.
            guard distance <= max(22, state.rect.width) else { continue }
            if best == nil || distance < best!.distance { best = (index, distance, state.rect, state.cycle) }
        }
        guard let best else { return }
        popped[best.index] = Popped(cycle: best.cycle, time: now, rect: best.rect)
        pops += 1
        PopSound.play()
        // A crisp tap plus a soft echo, like a real pop.
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.9)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.5)
        }
    }

    private static var screenSize: CGSize {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.screen.bounds.size ?? CGSize(width: 390, height: 844)
    }
}

/// A juicy bubble "plop", made in code (no sound file): a tiny click as the skin breaks, then a
/// quick rising resonance (that's how real bubbles sound), with a little random pitch so no two
/// pops are the same. Ambient: silent with the ringer off.
@MainActor
enum PopSound {
    private static var players: [AVAudioPlayer] = []
    private static var next = 0

    static func play() {
        if players.isEmpty {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
            // Five pitches, played round-robin so quick pops can overlap.
            players = [0.85, 1.0, 1.12, 0.93, 1.25].compactMap { pitch in
                let p = try? AVAudioPlayer(data: wav(pitch: pitch))
                p?.volume = 0.9
                p?.prepareToPlay()
                return p
            }
        }
        guard !players.isEmpty else { return }
        let player = players[next % players.count]
        next += 1
        player.currentTime = 0
        player.play()
    }

    /// 110 ms: 4 ms filtered click + a sine sliding up (~420 → 1300 Hz) with a fast decay
    /// and a quieter octave for body. 16-bit mono WAV.
    nonisolated static func wav(pitch: Double) -> Data {
        let rate = 44_100
        let count = rate * 110 / 1000
        var samples = [Int16]()
        samples.reserveCapacity(count)
        var phase = 0.0
        var noise: UInt32 = 0x9E3779B9
        var smoothed = 0.0
        for n in 0..<count {
            let t = Double(n) / Double(rate)
            // Rising "plop": exponential sweep, fast at first.
            let freq = pitch * (420 + 880 * (1 - exp(-t * 38)))
            phase += 2 * .pi * freq / Double(rate)
            let attack = min(1, t / 0.002)
            let body = attack * exp(-t * 42)
            var value = sin(phase) * body + 0.35 * sin(phase * 2) * body * exp(-t * 30)
            // The click: a few milliseconds of softened noise.
            if t < 0.004 {
                noise = noise &* 1_664_525 &+ 1_013_904_223
                let white = Double(Int32(bitPattern: noise)) / Double(Int32.max)
                smoothed += (white - smoothed) * 0.35
                value += smoothed * 0.6 * (1 - t / 0.004)
            }
            samples.append(Int16(max(-1, min(1, value * 0.85)) * Double(Int16.max)))
        }
        var data = Data()
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = samples.count * 2
        data.append(contentsOf: Array("RIFF".utf8)); put(UInt32(36 + bytes))
        data.append(contentsOf: Array("WAVE".utf8)); data.append(contentsOf: Array("fmt ".utf8))
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(UInt32(rate)); put(UInt32(rate * 2)); put(UInt16(2)); put(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); put(UInt32(bytes))
        for s in samples { put(s) }
        return data
    }
}

/// Nemo's voice when you touch him: four different cartoon-fish sounds, played in turn so every
/// tap sounds different. Made in code from short sine "chirps" (no sound files). Ambient: silent
/// with the ringer off.
@MainActor
enum FishSound {
    private static var players: [AVAudioPlayer] = []
    private static var next = 0

    /// One chirp: start (s), length (s), frequency from → to (Hz), wobble depth.
    struct Chirp: Sendable {
        let start: Double, length: Double, from: Double, to: Double
        var wobble = 0.03
        var curve = 2.0
    }

    /// 1 "blub-blip" (giggly rise), 2 "blup-blup-blup" (bubbles), 3 "hihihi" (tickled),
    /// 4 "bo-ing" (surprised boop down and up).
    nonisolated static let voices: [[Chirp]] = [
        [Chirp(start: 0, length: 0.09, from: 520, to: 820), Chirp(start: 0.12, length: 0.12, from: 700, to: 1250)],
        [Chirp(start: 0, length: 0.07, from: 300, to: 620, wobble: 0, curve: 0.5),
         Chirp(start: 0.1, length: 0.07, from: 360, to: 720, wobble: 0, curve: 0.5),
         Chirp(start: 0.2, length: 0.08, from: 420, to: 860, wobble: 0, curve: 0.5)],
        [Chirp(start: 0, length: 0.05, from: 1300, to: 1500, wobble: 0.05),
         Chirp(start: 0.07, length: 0.05, from: 1150, to: 1350, wobble: 0.05),
         Chirp(start: 0.14, length: 0.05, from: 1250, to: 1450, wobble: 0.05),
         Chirp(start: 0.21, length: 0.07, from: 1100, to: 1600, wobble: 0.05)],
        [Chirp(start: 0, length: 0.12, from: 900, to: 380, wobble: 0.02, curve: 1),
         Chirp(start: 0.13, length: 0.18, from: 380, to: 1100, wobble: 0.08, curve: 1.6)],
    ]

    /// Too many taps: a wobbly, sinking "bleeuargh" with a gurgle.
    nonisolated static let sick: [Chirp] = [
        Chirp(start: 0, length: 0.38, from: 520, to: 150, wobble: 0.14, curve: 1),
        Chirp(start: 0.05, length: 0.3, from: 260, to: 90, wobble: 0.2, curve: 1),
        Chirp(start: 0.42, length: 0.06, from: 220, to: 420, wobble: 0, curve: 0.5),
        Chirp(start: 0.5, length: 0.06, from: 200, to: 380, wobble: 0, curve: 0.5),
    ]
    private static var sickPlayer: AVAudioPlayer?

    static func playSick() {
        if sickPlayer == nil {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
            sickPlayer = try? AVAudioPlayer(data: wav(sick))
            sickPlayer?.volume = 0.85
        }
        sickPlayer?.currentTime = 0
        sickPlayer?.play()
    }

    static func play() {
        if players.isEmpty {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
            players = voices.compactMap { voice in
                let p = try? AVAudioPlayer(data: wav(voice))
                p?.volume = 0.8
                p?.prepareToPlay()
                return p
            }
        }
        guard !players.isEmpty else { return }
        let player = players[next % players.count]
        next += 1
        player.currentTime = 0
        player.play()
    }

    /// Soft sine chirps with a round envelope and a gentle octave. 16-bit mono WAV.
    nonisolated static func wav(_ chirps: [Chirp]) -> Data {
        let rate = 44_100
        let total = (chirps.map { $0.start + $0.length }.max() ?? 0.1) + 0.02
        let count = Int(Double(rate) * total)
        var samples = [Double](repeating: 0, count: count)
        for chirp in chirps {
            var phase = 0.0
            let first = Int(chirp.start * Double(rate))
            let length = Int(chirp.length * Double(rate))
            for n in 0..<length where first + n < count {
                let t = Double(n) / Double(rate)
                let x = t / chirp.length
                let sweep = pow(x, chirp.curve)
                let freq = (chirp.from + (chirp.to - chirp.from) * sweep) * (1 + chirp.wobble * sin(2 * .pi * 28 * t))
                phase += 2 * .pi * freq / Double(rate)
                let envelope = sin(.pi * min(1, x * 1.15)) * (1 - 0.3 * x)
                samples[first + n] += (sin(phase) + 0.22 * sin(phase * 2)) * envelope * 0.7
            }
        }
        var data = Data()
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = samples.count * 2
        data.append(contentsOf: Array("RIFF".utf8)); put(UInt32(36 + bytes))
        data.append(contentsOf: Array("WAVE".utf8)); data.append(contentsOf: Array("fmt ".utf8))
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(UInt32(rate)); put(UInt32(rate * 2)); put(UInt16(2)); put(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); put(UInt32(bytes))
        for s in samples { put(Int16(max(-1, min(1, s)) * Double(Int16.max))) }
        return data
    }
}

// MARK: - Clownfish

/// Nemo himself: an orange clownfish (klaun očkatý) with three white bands edged in black,
/// big friendly eye and a little smile. Drawn in code so it stays sharp at any size; faces left.
struct ClownfishShape: View {
    var size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            // Design space 100 × 70.
            let k = min(canvas.width / 100, canvas.height / 70)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
            let orange = Color(hex: "#FF7A1A"), deep = Color(hex: "#F25C05"), ink = Color(hex: "#1F1A17")
            let line = StrokeStyle(lineWidth: 2.4 * k, lineCap: .round, lineJoin: .round)

            func fin(_ path: Path) {
                context.fill(path, with: .color(orange))
                context.stroke(path, with: .color(ink), style: line)
            }
            func rays(_ from: CGPoint, _ tos: [CGPoint]) {
                for to in tos {
                    var ray = Path()
                    ray.move(to: from)
                    ray.addLine(to: to)
                    context.stroke(ray, with: .color(deep.opacity(0.7)), style: StrokeStyle(lineWidth: 1 * k, lineCap: .round))
                }
            }
            // Tail with a white-and-black trim and fin rays.
            var tail = Path()
            tail.move(to: p(74, 35))
            tail.addQuadCurve(to: p(96, 16), control: p(84, 22))
            tail.addQuadCurve(to: p(91, 35), control: p(88, 26))
            tail.addQuadCurve(to: p(96, 54), control: p(88, 44))
            tail.addQuadCurve(to: p(74, 35), control: p(84, 48))
            fin(tail)
            rays(p(76, 35), [p(92, 21), p(89, 30), p(89, 40), p(92, 49)])
            var tailTrim = Path()
            tailTrim.move(to: p(94.5, 18))
            tailTrim.addQuadCurve(to: p(89.5, 35), control: p(87, 26))
            tailTrim.addQuadCurve(to: p(94.5, 52), control: p(87, 44))
            context.stroke(tailTrim, with: .color(.white), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
            // Dorsal fin.
            var dorsal = Path()
            dorsal.move(to: p(30, 16))
            dorsal.addQuadCurve(to: p(52, 6), control: p(38, 4))
            dorsal.addQuadCurve(to: p(66, 18), control: p(64, 8))
            fin(dorsal)
            rays(p(48, 16), [p(38, 8), p(46, 6.5), p(55, 7.5), p(62, 12)])
            // Belly fin.
            var belly = Path()
            belly.move(to: p(40, 54))
            belly.addQuadCurve(to: p(52, 66), control: p(42, 64))
            belly.addQuadCurve(to: p(58, 54), control: p(58, 60))
            fin(belly)

            // Body with three white bands.
            let body = Path(ellipseIn: CGRect(origin: p(6, 13), size: CGSize(width: 74 * k, height: 44 * k)))
            context.fill(body, with: .linearGradient(Gradient(colors: [orange, deep]),
                                                      startPoint: p(40, 13), endPoint: p(40, 57)))
            context.drawLayer { layer in
                layer.clip(to: body)
                for (x, width, bend) in [(CGFloat(29), CGFloat(9), CGFloat(5)), (47, 10, 3), (68, 7, 2)] {
                    var band = Path()
                    band.move(to: p(x - width / 2, 8))
                    band.addQuadCurve(to: p(x - width / 2, 62), control: p(x - width / 2 - bend, 35))
                    band.addLine(to: p(x + width / 2, 62))
                    band.addQuadCurve(to: p(x + width / 2, 8), control: p(x + width / 2 - bend, 35))
                    band.closeSubpath()
                    layer.fill(band, with: .color(.white))
                    layer.stroke(band, with: .color(ink), style: StrokeStyle(lineWidth: 1.8 * k))
                }
            }
            // Glossy shine on the back.
            context.fill(Path(ellipseIn: CGRect(origin: p(22, 16), size: CGSize(width: 40 * k, height: 7 * k))),
                         with: .color(.white.opacity(0.3)))
            context.stroke(body, with: .color(ink), style: line)

            // Side fin, cheek, eye and smile.
            var side = Path()
            side.move(to: p(30, 38))
            side.addQuadCurve(to: p(40, 48), control: p(40, 38))
            side.addQuadCurve(to: p(30, 38), control: p(32, 46))
            fin(side)
            context.fill(Path(ellipseIn: CGRect(origin: p(10, 36), size: CGSize(width: 8 * k, height: 5 * k))),
                         with: .color(Color(hex: "#FF9EB5").opacity(0.75)))
            // Big friendly eye: white, orange-brown iris, pupil and two sparkles.
            let eye = Path(ellipseIn: CGRect(origin: p(9.5, 19.5), size: CGSize(width: 14 * k, height: 14 * k)))
            context.fill(eye, with: .color(.white))
            context.stroke(eye, with: .color(ink), style: StrokeStyle(lineWidth: 1.6 * k))
            context.fill(Path(ellipseIn: CGRect(origin: p(11.5, 22), size: CGSize(width: 9.5 * k, height: 9.5 * k))),
                         with: .color(Color(hex: "#8A4B14")))
            context.fill(Path(ellipseIn: CGRect(origin: p(13, 23.5), size: CGSize(width: 6.5 * k, height: 6.5 * k))), with: .color(ink))
            context.fill(Path(ellipseIn: CGRect(origin: p(13.6, 23.8), size: CGSize(width: 3 * k, height: 3 * k))), with: .color(.white))
            context.fill(Path(ellipseIn: CGRect(origin: p(17.4, 27.6), size: CGSize(width: 1.4 * k, height: 1.4 * k))), with: .color(.white))
            // Smile with a little open mouth.
            var smile = Path()
            smile.move(to: p(7.5, 39.5))
            smile.addQuadCurve(to: p(15.5, 42.5), control: p(10, 44.5))
            context.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: 1.8 * k, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(origin: p(9.3, 40.6), size: CGSize(width: 3.6 * k, height: 2.4 * k))),
                         with: .color(Color(hex: "#E85D75")))
        }
        .frame(width: size * 1.15, height: size * 0.8)
        .accessibilityHidden(true)
    }
}

// MARK: - Swimming Nemo

/// Taps on Nemo in the scene on Dnes: a somersault and a sound each time; seven taps within
/// 3 seconds make him seasick for a moment.
@MainActor
@Observable
final class NemoTaps {
    private(set) var pokes = 0
    private(set) var isSick = false
    private var taps: [Date] = []

    func tap() {
        guard !isSick else { return }
        let now = Date()
        taps = taps.filter { now.timeIntervalSince($0) < 3 } + [now]
        if taps.count >= 7 {
            taps = []
            isSick = true
            FishSound.playSick()
            Task {
                try? await Task.sleep(for: .seconds(3.2))
                isSick = false
            }
        } else {
            pokes += 1
            FishSound.play()
        }
    }
}

/// A small Nemo bobbing in a card. A tap makes him do a happy flip.
struct SwimmingFish: View {
    var size: CGFloat = 84
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flips = 0
    @State private var taps: [Date] = []
    @State private var isSick = false
    @State private var sickTurns = 0

    var body: some View {
        ClownfishShape(size: size)
            // Poor Nemo goes green when tapped too much.
            .hueRotation(.degrees(isSick ? 75 : 0))
            .saturation(isSick ? 0.7 : 1)
            .rotation3DEffect(.degrees(Double(flips) * 360), axis: (x: 0, y: 1, z: 0))
            .animation(.spring(duration: 0.8, bounce: 0.4), value: flips)
            .rotationEffect(.degrees(isSick ? Double(sickTurns % 2 == 0 ? -14 : 14) : 0))
            .animation(isSick ? .easeInOut(duration: 0.18).repeatCount(9, autoreverses: true) : .default, value: sickTurns)
            .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { fish, phase in
                fish
                    .offset(x: phase * -6, y: phase * -7)
                    .rotationEffect(.degrees(-8 + phase * 6))
            } animation: { _ in .easeInOut(duration: 1.6) }
            .overlay(alignment: .topLeading) {
                if !reduceMotion && !isSick {
                    BubbleTrail().offset(x: -6, y: -14)
                }
            }
            .overlay(alignment: .leading) {
                if isSick { SickSplash(size: size).offset(x: -size * 0.05, y: size * 0.12) }
            }
            .onTapGesture(perform: tap)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: flips)
            .sensoryFeedback(.error, trigger: isSick) { _, sick in sick }
            .accessibilityHidden(true)
    }

    /// Each tap: a flip and a sound. Seven taps within 3 seconds: Nemo gets seasick (bleh!),
    /// turns green, wobbles and recovers after a moment.
    private func tap() {
        guard !isSick else { return }
        let now = Date()
        taps = taps.filter { now.timeIntervalSince($0) < 3 } + [now]
        if taps.count >= 7 {
            taps = []
            withAnimation(.easeInOut(duration: 0.3)) { isSick = true }
            sickTurns += 1
            FishSound.playSick()
            Task {
                try? await Task.sleep(for: .seconds(3.2))
                withAnimation(.easeInOut(duration: 0.6)) { isSick = false }
            }
        } else {
            flips += 1
            FishSound.play()
        }
    }
}

/// Green droplets spluttering out of Nemo's mouth and falling down.
struct SickSplash: View {
    let size: CGFloat
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(start)
            Canvas { gc, canvas in
                for i in 0..<14 {
                    let delay = Double(i) * 0.09
                    let age = t - delay
                    guard age > 0, age < 1.4 else { continue }
                    let spread = Double((i * 37) % 11) / 10 - 0.5
                    let x = 12 - age * (40 + 30 * Double(i % 3)) * (0.6 + spread * 0.4)
                    let y = canvas.height * 0.35 + age * age * 90 + spread * 8
                    let r = 2.5 + Double(i % 3)
                    gc.opacity = max(0, 1 - age / 1.4)
                    gc.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2.4)),
                            with: .color(Color(hex: i % 2 == 0 ? "#8BC34A" : "#B5D334")))
                }
            }
        }
        .frame(width: size * 0.8, height: size)
        .allowsHitTesting(false)
        .onAppear { start = Date() }
    }
}

/// Three little bubbles rising from Nemo's mouth.
private struct BubbleTrail: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = ((t / 2.4) + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    Circle()
                        .stroke(Theme.sea.opacity(0.6), lineWidth: 1)
                        .frame(width: 5 + CGFloat(i) * 2, height: 5 + CGFloat(i) * 2)
                        .offset(x: sin(p * 6) * 3, y: -p * 26)
                        .opacity(1 - p)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Wavy edge

/// A gentle wave along the bottom of the greeting card.
struct WaveShape: Shape {
    var amplitude: CGFloat = 5
    var waves: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.midY))
        let step = rect.width / 60
        for i in 0...60 {
            let x = CGFloat(i) * step
            let y = rect.midY + sin(x / rect.width * .pi * 2 * waves) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.maxY))
        path.addLine(to: CGPoint(x: 0, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Tick-off burst

/// A ring of tiny sparkles that pops when `trigger` turns true (a task or habit ticked off).
struct SparkleBurst: ViewModifier {
    let active: Bool
    var color: Color = Theme.done
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pop = 0

    func body(content: Content) -> some View {
        content
            .symbolEffect(.bounce, value: pop)
            .overlay {
                if !reduceMotion {
                    ZStack {
                        ForEach(0..<6, id: \.self) { i in
                            Image(systemName: i.isMultiple(of: 2) ? "sparkle" : "circle.fill")
                                .font(.system(size: i.isMultiple(of: 2) ? 8 : 4))
                                .foregroundStyle(i.isMultiple(of: 3) ? Theme.brand : color)
                                .keyframeAnimator(initialValue: 0.0, trigger: pop) { view, progress in
                                    let angle = Double(i) / 6 * 2 * .pi
                                    return view
                                        .offset(x: cos(angle) * 18 * progress, y: sin(angle) * 18 * progress)
                                        .opacity(progress == 0 ? 0 : 1 - progress)
                                        .scaleEffect(0.6 + progress * 0.6)
                                } keyframes: { _ in
                                    LinearKeyframe(0.0, duration: 0.01)
                                    CubicKeyframe(1.0, duration: 0.5)
                                    LinearKeyframe(0.0, duration: 0.01)
                                }
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: active) { _, now in
                if now { pop += 1 }
            }
    }
}

extension View {
    /// Pops sparkles when `active` becomes true.
    func sparkleBurst(when active: Bool, color: Color = Theme.done) -> some View {
        modifier(SparkleBurst(active: active, color: color))
    }

    /// The soft, slightly tinted shadow under cards.
    func softShadow(_ color: Color = Theme.sea) -> some View {
        shadow(color: color.opacity(0.12), radius: 10, y: 4)
    }
}
