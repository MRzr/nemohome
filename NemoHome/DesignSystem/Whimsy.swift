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

/// Soft sea gradient with a few blurry colour blobs and slowly rising bubbles.
struct SeaBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Theme.background
            // Blobs: peach top-left, sea-foam bottom-right.
            Circle().fill(Theme.brand.opacity(scheme == .dark ? 0.10 : 0.14))
                .frame(width: 320, height: 320).blur(radius: 70).offset(x: -140, y: -300)
            Circle().fill(Theme.home.opacity(scheme == .dark ? 0.10 : 0.14))
                .frame(width: 360, height: 360).blur(radius: 80).offset(x: 150, y: 320)
            Circle().fill(Theme.habit.opacity(scheme == .dark ? 0.08 : 0.10))
                .frame(width: 220, height: 220).blur(radius: 60).offset(x: 160, y: -60)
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
                context.opacity = 0.6 * state.fade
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

/// Nemo's happy "blub-blip" when you touch him: two quick, round, rising chirps with a tiny
/// wobble, like a cartoon fish giggling underwater. Made in code; three variants so it isn't
/// the same every time. Ambient: silent with the ringer off.
@MainActor
enum FishSound {
    private static var players: [AVAudioPlayer] = []
    private static var next = 0

    static func play() {
        if players.isEmpty {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
            players = [1.0, 1.15, 0.9].compactMap { pitch in
                let p = try? AVAudioPlayer(data: wav(pitch: pitch))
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

    /// Two chirps (90 ms and 120 ms, 30 ms apart): soft sine sweeping up with a 28 Hz wobble
    /// and a gentle octave, round attack and decay. 16-bit mono WAV.
    nonisolated static func wav(pitch: Double) -> Data {
        let rate = 44_100
        let chirps: [(start: Double, length: Double, from: Double, to: Double)] = [
            (0.0, 0.09, 520, 820), (0.12, 0.12, 700, 1250)
        ]
        let total = 0.26
        let count = Int(Double(rate) * total)
        var samples = [Int16](repeating: 0, count: count)
        for chirp in chirps {
            var phase = 0.0
            let first = Int(chirp.start * Double(rate))
            let length = Int(chirp.length * Double(rate))
            for n in 0..<length where first + n < count {
                let t = Double(n) / Double(rate)
                let x = t / chirp.length
                let freq = pitch * (chirp.from + (chirp.to - chirp.from) * x * x) * (1 + 0.03 * sin(2 * .pi * 28 * t))
                phase += 2 * .pi * freq / Double(rate)
                let envelope = sin(.pi * min(1, x * 1.15)) * (1 - 0.3 * x)
                let value = (sin(phase) + 0.22 * sin(phase * 2)) * envelope * 0.7
                let mixed = Double(samples[first + n]) / Double(Int16.max) + value
                samples[first + n] = Int16(max(-1, min(1, mixed)) * Double(Int16.max))
            }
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

// MARK: - Swimming Nemo

/// Nemo bobbing in the greeting card. A tap makes him do a happy flip.
struct SwimmingFish: View {
    var size: CGFloat = 84
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flips = 0

    var body: some View {
        Text("🐠")
            .font(.system(size: size))
            .rotation3DEffect(.degrees(Double(flips) * 360), axis: (x: 0, y: 1, z: 0))
            .animation(.spring(duration: 0.8, bounce: 0.4), value: flips)
            .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { fish, phase in
                fish
                    .offset(x: phase * -6, y: phase * -7)
                    .rotationEffect(.degrees(-8 + phase * 6))
            } animation: { _ in .easeInOut(duration: 1.6) }
            .overlay(alignment: .topLeading) {
                if !reduceMotion {
                    BubbleTrail().offset(x: -6, y: -14)
                }
            }
            .onTapGesture {
                flips += 1
                FishSound.play()
            }
            .sensoryFeedback(.impact(flexibility: .soft), trigger: flips)
            .accessibilityHidden(true)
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
