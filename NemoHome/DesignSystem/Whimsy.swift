import SwiftUI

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

    private static let bubbles: [(x: Double, size: Double, speed: Double, delay: Double)] = (0..<14).map { i in
        let r = Double((i * 7919) % 100) / 100
        let s = Double((i * 104_729) % 100) / 100
        return (x: (Double(i) + r) / 14, size: 6 + 16 * s, speed: 18 + 22 * r, delay: 40 * s)
    }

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
        Canvas { context, size in
            for bubble in Self.bubbles {
                let travel = size.height + 60
                let progress = ((time + bubble.delay) / bubble.speed).truncatingRemainder(dividingBy: 1)
                let y = size.height + 30 - progress * travel
                let wobble = sin((time + bubble.delay) * 1.3) * 8
                let rect = CGRect(x: bubble.x * size.width + wobble, y: y, width: bubble.size, height: bubble.size)
                let fade = min(1, progress * 4) * min(1, (1 - progress) * 3)
                context.opacity = 0.55 * fade
                context.stroke(Circle().path(in: rect), with: .color(Theme.sea.opacity(0.55)), lineWidth: 1.2)
                let shine = CGRect(x: rect.minX + rect.width * 0.25, y: rect.minY + rect.height * 0.2,
                                   width: rect.width * 0.25, height: rect.height * 0.25)
                context.fill(Circle().path(in: shine), with: .color(.white.opacity(0.8)))
            }
        }
    }
}

// MARK: - Swimming Nemo

/// Nemo bobbing in the greeting card. A tap makes him do a happy flip.
struct SwimmingFish: View {
    var size: CGFloat = 54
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
            .onTapGesture { flips += 1 }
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
