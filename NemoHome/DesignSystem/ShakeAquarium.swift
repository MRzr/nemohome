import SwiftUI
import UIKit

// MARK: - Shake detection

extension Notification.Name {
    static let nemoDeviceShaken = Notification.Name("nemoDeviceShaken")
}

extension UIWindow {
    /// The phone was shaken: tell SwiftUI (UIKit only reports shakes to the responder chain).
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: .nemoDeviceShaken, object: nil)
        }
        super.motionEnded(motion, with: event)
    }
}

// MARK: - Storm in the aquarium

/// Shake the phone and the water in Nemo's aquarium sloshes from side to side, the sand flies,
/// bubbles burst out and Nemo tumbles around dizzy before he settles and complains.
/// Tap anywhere to close; it also closes by itself after a few seconds.
struct ShakeAquariumOverlay: View {
    var onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var line = ShakeAquariumOverlay.lines.randomElement() ?? ""

    /// What dizzy Nemo says once the water calms down.
    static let lines = [
        "Hej! Kdo to tu třese? 😵‍💫",
        "Bouře v akvárku! Už je mi líp… asi 🫧",
        "Tohle nebyla vlna, to bylo tsunami! 🌊",
        "Svět se točí… a já s ním 🌀",
        "Příště mě prosím jen pohlaď 🐠",
        "Wííí! Ještě jednou! …ne, radši ne 🤢",
    ]

    /// How long the whole show lasts.
    static let duration: Double = 4.2

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(start)
            // The shaking dies down over the first 2.6 s.
            let storm = reduceMotion ? 0 : max(0, 1 - t / 2.6)
            ZStack {
                Color.black.opacity(0.35 * min(1, t * 4) * fadeOut(t))
                    .ignoresSafeArea()
                VStack(spacing: 18) {
                    tank(t: t, storm: storm)
                        .frame(width: 300, height: 240)
                        .rotationEffect(.degrees(sin(t * 22) * 7 * storm))
                        .offset(x: sin(t * 27) * 14 * storm)
                    Text(line)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(.regularMaterial, in: Capsule())
                        .opacity(t > (reduceMotion ? 0.3 : 2.2) ? 1 : 0)
                        .scaleEffect(t > (reduceMotion ? 0.3 : 2.2) ? 1 : 0.6)
                        .animation(.spring(duration: 0.4, bounce: 0.5), value: t > (reduceMotion ? 0.3 : 2.2))
                }
                .scaleEffect(0.85 + 0.15 * min(1, t * 5))
                .opacity(fadeOut(t))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onClose)
        .onAppear {
            start = Date()
            FishSound.playSick()
        }
        .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: start)
        .task {
            try? await Task.sleep(for: .seconds(Self.duration))
            onClose()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bouře v akvárku. \(line)")
        .accessibilityAddTraits(.isButton)
    }

    private func fadeOut(_ t: Double) -> Double {
        max(0, min(1, (Self.duration - t) / 0.4))
    }

    @ViewBuilder private func tank(t: Double, storm: Double) -> some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                // Glass
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.white.opacity(0.25))
                // Water, tilting and sloshing
                SloshingWater(time: t, storm: storm)
                    .fill(LinearGradient(colors: [Color(hex: "#7FD3F7"), Theme.sea],
                                         startPoint: .top, endPoint: .bottom))
                // Sand
                SloshingSand(time: t, storm: storm)
                    .fill(Color(hex: "#F2D49B"))
                // Flying sand grains and bubbles
                Canvas { gc, canvas in
                    for i in 0..<26 {
                        let seed = Double(i)
                        let phase = (t * (0.9 + seed.truncatingRemainder(dividingBy: 5) * 0.15) + seed / 26)
                            .truncatingRemainder(dividingBy: 1)
                        let x = canvas.width * (0.08 + (seed * 37).truncatingRemainder(dividingBy: 84) / 100)
                            + sin(t * 9 + seed) * 18 * storm
                        let y = canvas.height * (0.95 - phase * 0.8)
                        let r = 3 + seed.truncatingRemainder(dividingBy: 4) * 2
                        gc.opacity = (1 - phase) * (0.35 + 0.65 * storm)
                        gc.stroke(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                                  with: .color(.white), lineWidth: 1.2)
                    }
                    guard storm > 0 else { return }
                    for i in 0..<18 {
                        let seed = Double(i)
                        let x = canvas.width * (0.1 + (seed * 53).truncatingRemainder(dividingBy: 80) / 100)
                            + sin(t * 13 + seed * 2) * 30 * storm
                        let y = canvas.height * 0.82 - abs(sin(t * 7 + seed)) * 70 * storm
                        gc.opacity = storm
                        gc.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3)),
                                with: .color(Color(hex: "#E0B36A")))
                    }
                }
                // Dizzy Nemo: tumbles while it storms, then floats in the middle wobbling.
                ClownfishShape(size: 92)
                    .frame(width: 92, height: 66)
                    .rotationEffect(.degrees(t * 540 * storm + sin(t * 4) * 10))
                    .offset(x: sin(t * 5.5) * size.width * 0.28 * storm,
                            y: cos(t * 7) * size.height * 0.18 * storm + sin(t * 2) * 4)
                    .hueRotation(.degrees(storm > 0.1 ? 0 : 40 * max(0, sin(t * 3))))
                // Dizzy stars once it calms down
                if storm < 0.2 {
                    Text("💫").font(.title2)
                        .offset(x: 30, y: -48 + sin(t * 4) * 3)
                        .rotationEffect(.degrees(t * 90))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.85), lineWidth: 3))
            .shadow(color: Theme.sea.opacity(0.4), radius: 18, y: 8)
        }
    }
}

/// The water: its surface tilts left and right and ripples while it storms.
private struct SloshingWater: Shape {
    var time: Double
    var storm: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let level = rect.height * 0.22
        let tilt = sin(time * 9) * rect.height * 0.22 * storm
        let steps = 50
        for i in 0...steps {
            let f = CGFloat(i) / CGFloat(steps)
            let x = rect.width * f
            let ripple = sin(f * .pi * 4 + time * 6) * (3 + 10 * storm)
            let y = level + (f - 0.5) * 2 * tilt + ripple
            if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

/// The sand at the bottom, slipping to the lower side.
private struct SloshingSand: Shape {
    var time: Double
    var storm: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let level = rect.height * 0.86
        let tilt = sin(time * 9 - 0.6) * rect.height * 0.06 * storm
        let steps = 30
        for i in 0...steps {
            let f = CGFloat(i) / CGFloat(steps)
            let y = level + (f - 0.5) * 2 * tilt + sin(f * .pi * 3) * 4
            if i == 0 { path.move(to: CGPoint(x: 0, y: y)) } else { path.addLine(to: CGPoint(x: rect.width * f, y: y)) }
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}
