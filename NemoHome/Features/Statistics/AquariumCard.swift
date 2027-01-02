import SwiftUI
import NemoCore

/// Nemo's aquarium: it fills up as you do things. Household chores plant seaweed and coral,
/// habit check-ins bring fish friends, shells pile up on the sand and badges add treasures.
/// This week's activity sets how many bubbles rise. Neglect clouds the water, grows algae,
/// droops the plants and sends the fish into hiding. Tap Nemo or a friend to hear them.
/// From 20:00 to 6:00 the tank goes to sleep: dark water, moonlight and glowing jellyfish.
struct AquariumCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let state = Aquarium.build(planner: store.planner, memberID: store.me.id, today: store.today,
                                   vacation: store.vacation,
                                   completedChallenges: SeasonalChallenge.completed(rooms: store.rooms, planner: store.planner),
                                   challengeRoomIDs: Set(store.rooms.filter(\.isChallenge).map(\.id)),
                                   goals: AppFeature.goals.isOn ? store.visibleGoals : [])
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Nemovo akvárko").font(.headline)
                    Spacer()
                    Text("Úroveň \(state.level)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Theme.sea.opacity(0.18), in: Capsule())
                }
                let night = AquariumNight.isNight(Date())
                Label(moodText(state, night: night),
                      systemImage: night ? "moon.stars.fill" : (state.health >= 0.45 ? "sparkles" : "drop.degreesign"))
                    .font(.subheadline)
                    .foregroundStyle(state.health >= 0.45 ? Theme.sea.readable : Color(hex: "#7A8B3C").readable)
                AquariumTank(state: state)
                    .frame(height: 230)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(.white.opacity(0.7), lineWidth: 3)
                    }
                    .shadow(color: Theme.sea.opacity(0.25), radius: 8, y: 4)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(state.next.enumerated()), id: \.offset) { _, goal in
                        HStack {
                            Text(goal.title).font(.subheadline)
                            Spacer()
                            Text("ještě \(goal.remaining) \(goal.unit)")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                Text("Úkoly doma sázejí rostlinky, návyky přivádějí kamarády, mušle padají na dno a odznaky přidávají poklady. Splněná sezónní výzva dá bonus. Když pár dní nic neuděláš, voda se zakalí a rybky se schovají. Přeskočený úkol doma neuškodí (teď nebyl potřeba), přeskočený návyk nebo úkol z výzvy uškodí čtvrtinou.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
    }
}

/// When the aquarium switches to its night look.
enum AquariumNight {
    static func isNight(_ date: Date, calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= 20 || hour < 6
    }
}

private func moodText(_ state: AquariumState, night: Bool) -> String {
    if night {
        switch state.mood {
        case .sparkling, .fine: return "Noc v akvárku: Nemo podřimuje a medúzy svítí"
        case .cloudy, .murky: return "Nemo usíná v kalné vodě… zítra mu zkus udělat radost"
        }
    }
    switch state.mood {
    case .sparkling: return "Voda jiskří a Nemo je nadšený"
    case .fine: return "Nemo je spokojený"
    case .cloudy: return "Voda se kalí, Nemo by uvítal trochu péče"
    case .murky: return "Akvárko zarůstá řasami… Splň něco a vyčistí se"
    }
}

/// The glass tank with everything in it, animated.
private struct AquariumTank: View {
    let state: AquariumState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
                let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
                let night = AquariumNight.isNight(context.date)
                ZStack(alignment: .topLeading) {
                    // Water and light.
                    LinearGradient(colors: [Color(hex: "#8FDCF8"), Color(hex: "#3A9BDC"), Color(hex: "#2273B5")],
                                   startPoint: .top, endPoint: .bottom)
                    LightRays(t: t).blendMode(.softLight)
                        .opacity(night ? 0 : state.health)
                    if night {
                        // Night: deep navy water and a soft moon glow from the surface.
                        LinearGradient(colors: [Color(hex: "#1B2A5C"), Color(hex: "#0E1A3D"), Color(hex: "#070F26")],
                                       startPoint: .top, endPoint: .bottom)
                            .opacity(0.82)
                        RadialGradient(colors: [Color(hex: "#FFF6C8").opacity(0.45), .clear],
                                       center: UnitPoint(x: 0.8, y: 0), startRadius: 4, endRadius: size.width * 0.45)
                            .allowsHitTesting(false)
                    }
                    // Neglect: the water turns green-brown.
                    Color(hex: "#6E7F35").opacity((1 - state.health) * 0.6)

                    // Plants behind, then sand, shells and treasures.
                    Canvas { gc, canvas in drawPlants(gc, canvas, t: t) }
                    Sand().fill(LinearGradient(colors: [Color(hex: "#F6E2B3"), Color(hex: "#E5C27E")],
                                               startPoint: .top, endPoint: .bottom))
                        .frame(height: size.height * 0.2)
                        .offset(y: size.height * 0.8)
                    ForEach(0..<state.shellsOnSand, id: \.self) { i in
                        Text(i % 3 == 2 ? "🦪" : "🐚")
                            .font(.system(size: 16))
                            .rotationEffect(.degrees(Double((i * 47) % 50) - 25))
                            .position(x: size.width * (0.06 + 0.88 * frac(i, 0.61)),
                                      y: size.height * (0.88 + 0.06 * frac(i, 0.37)))
                    }
                    ForEach(Array(state.treasures.enumerated()), id: \.offset) { i, treasure in
                        Text(treasure)
                            .font(.system(size: 24))
                            .position(x: size.width * (0.12 + 0.76 * frac(i + 3, 0.43)), y: size.height * 0.84)
                    }

                    // Friends and Nemo.
                    ForEach(Array(state.visibleFriends.enumerated()), id: \.offset) { i, friend in
                        let swim = path(i + 1, t: night ? t * 0.45 : t, size: size)
                        Text(friend.emoji)
                            .font(.system(size: 26))
                            .scaleEffect(x: swim.goingRight ? -1 : 1, y: 1)
                            .position(swim.point)
                            .onTapGesture { FishSound.play() }
                            .accessibilityLabel(friend.name)
                    }
                    let nemo = path(0, t: t * (0.5 + 0.5 * state.health) * (night ? 0.45 : 1), size: size)
                    ClownfishShape(size: 46)
                        .scaleEffect(x: nemo.goingRight ? -1 : 1, y: 1)
                        .position(nemo.point)
                        .onTapGesture { FishSound.play() }
                        .accessibilityLabel("Nemo")

                    // Night: glowing jellyfish drifting up and down.
                    if night {
                        Canvas { gc, canvas in drawJellyfish(gc, canvas, t: t) }
                            .allowsHitTesting(false)
                    }

                    // Bubbles: more when the week was busy.
                    Canvas { gc, canvas in
                        let count = 2 + Int(state.liveliness * state.health * 12)
                        for i in 0..<count {
                            let speed = 0.12 + 0.05 * frac(i, 0.29)
                            let p = (t * speed + frac(i, 0.71)).truncatingRemainder(dividingBy: 1)
                            let x = canvas.width * (0.05 + 0.9 * frac(i, 0.53)) + sin(t * 2 + Double(i)) * 4
                            let y = canvas.height * (0.82 - 0.86 * p)
                            let r = 2 + 4 * frac(i, 0.83)
                            gc.opacity = 0.7 * (1 - p * 0.6)
                            gc.stroke(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                                      with: .color(.white), lineWidth: 1.2)
                        }
                    }
                    .allowsHitTesting(false)

                    if state.health < 0.45 {
                        Canvas { gc, canvas in
                            let amount = Int((0.45 - state.health) / 0.45 * 40) + 6
                            for i in 0..<amount {
                                let onLeft = i % 2 == 0
                                let x = onLeft ? canvas.width * 0.08 * frac(i, 0.3) : canvas.width * (1 - 0.08 * frac(i, 0.3))
                                let y = canvas.height * frac(i, 0.77)
                                let r = 4 + 9 * frac(i, 0.55)
                                gc.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 1.6)),
                                        with: .color(Color(hex: i % 3 == 0 ? "#5B7F2A" : "#7C9A3A").opacity(0.55)))
                            }
                        }
                        .allowsHitTesting(false)
                    }

                    if state.level == 1 {
                        Text("Splň první úkol doma nebo návyk a akvárko začne ožívat 🌱")
                            .font(.footnote.weight(.medium))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .padding(10)
                            .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
                            .frame(width: size.width * 0.8)
                            .position(x: size.width / 2, y: size.height * 0.3)
                    }
                }
            }
        }
    }

    /// A deterministic pseudo-random 0…1 for item i.
    private func frac(_ i: Int, _ seed: Double) -> Double {
        let v = sin(Double(i + 1) * 12.9898 * seed + seed * 78.233) * 43758.5453
        return v - floor(v)
    }

    /// Lazy figure-of-eight swimming; returns where the fish is and which way it faces.
    private func path(_ i: Int, t: Double, size: CGSize) -> (point: CGPoint, goingRight: Bool) {
        let speed = 0.18 + 0.12 * frac(i, 0.41)
        let phase = frac(i, 0.67) * 2 * .pi
        let a = t * speed + phase
        let x = size.width * (0.5 + 0.38 * sin(a))
        let y = size.height * (0.18 + 0.5 * frac(i, 0.19)) + sin(a * 2.1) * 10
        return (CGPoint(x: x, y: y), cos(a) > 0)
    }

    /// Two or three translucent jellyfish: a glowing halo, a domed bell and wavy tentacles.
    private func drawJellyfish(_ gc: GraphicsContext, _ canvas: CGSize, t: Double) {
        let tints = [Color(hex: "#C9A7FF"), Color(hex: "#8FF3FF"), Color(hex: "#FFB3E6")]
        let count = state.level >= 3 ? 3 : 2
        for i in 0..<count {
            let pulse = sin(t * 1.6 + Double(i) * 2.1)
            let x = canvas.width * (0.2 + 0.3 * Double(i)) + sin(t * 0.25 + Double(i)) * 18
            let y = canvas.height * (0.32 + 0.12 * frac(i, 0.71)) + sin(t * 0.5 + Double(i) * 1.7) * 14
            let w = 26.0 + 6 * frac(i, 0.37)
            let bellW = w * (1 + 0.08 * pulse)
            let bellH = w * 0.62 * (1 - 0.08 * pulse)
            let tint = tints[i % tints.count]

            // Glow halo.
            let halo = CGRect(x: x - w * 1.4, y: y - w * 1.1, width: w * 2.8, height: w * 2.6)
            gc.fill(Path(ellipseIn: halo),
                    with: .radialGradient(Gradient(colors: [tint.opacity(0.45), tint.opacity(0)]),
                                          center: CGPoint(x: x, y: y), startRadius: 2, endRadius: w * 1.4))

            // Tentacles.
            for k in 0..<4 {
                let startX = x - bellW * 0.35 + bellW * 0.7 * Double(k) / 3
                var tentacle = Path()
                tentacle.move(to: CGPoint(x: startX, y: y))
                let len = w * (1.1 + 0.3 * frac(i * 5 + k, 0.29))
                for step in 1...6 {
                    let f = Double(step) / 6
                    let wave = sin(t * 2.4 + Double(k) + f * 5) * 4 * f
                    tentacle.addLine(to: CGPoint(x: startX + wave, y: y + len * f))
                }
                gc.stroke(tentacle, with: .color(tint.opacity(0.7)),
                          style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }

            // Bell.
            var bell = Path()
            bell.move(to: CGPoint(x: x - bellW / 2, y: y))
            bell.addCurve(to: CGPoint(x: x + bellW / 2, y: y),
                          control1: CGPoint(x: x - bellW / 2, y: y - bellH * 1.35),
                          control2: CGPoint(x: x + bellW / 2, y: y - bellH * 1.35))
            bell.addQuadCurve(to: CGPoint(x: x - bellW / 2, y: y),
                              control: CGPoint(x: x, y: y + bellH * 0.25))
            gc.fill(bell, with: .linearGradient(Gradient(colors: [.white.opacity(0.85), tint.opacity(0.75)]),
                                                startPoint: CGPoint(x: x, y: y - bellH),
                                                endPoint: CGPoint(x: x, y: y)))
            gc.stroke(bell, with: .color(.white.opacity(0.6)), lineWidth: 1)
        }
    }

    private func drawPlants(_ gc: GraphicsContext, _ canvas: CGSize, t: Double) {
        let colors: [AquariumState.Plant: [Color]] = [
            .seaweed: [Color(hex: "#3FAE6A"), Color(hex: "#2E8B57")],
            .kelp: [Color(hex: "#7BBF3A"), Color(hex: "#5A9A2A")],
            .coral: [Color(hex: "#FF8A80"), Color(hex: "#F06292")],
            .anemone: [Color(hex: "#BA68C8"), Color(hex: "#9C4DCC")],
            .grass: [Color(hex: "#9CCC65"), Color(hex: "#7CB342")],
            .fan: [Color(hex: "#FFB74D"), Color(hex: "#FF9800")],
        ]
        for (i, plant) in state.plants.enumerated() {
            let baseX = canvas.width * (0.05 + 0.9 * frac(i, 0.47))
            let baseY = canvas.height * 0.86
            let height = canvas.height * (0.28 + 0.22 * frac(i, 0.13)) * (0.55 + 0.45 * state.health)
            let droop = (1 - state.health) * 26
            let palette = colors[plant] ?? [.green, .green]
            let blades = plant == .grass ? 5 : (plant == .coral || plant == .fan ? 4 : 3)
            for b in 0..<blades {
                var blade = Path()
                let spread = (Double(b) - Double(blades - 1) / 2) * 7
                let sway = sin(t * 1.3 + Double(i) + Double(b) * 0.7) * 8 * state.health + droop
                let h = height * (0.75 + 0.25 * frac(i * 7 + b, 0.31))
                blade.move(to: CGPoint(x: baseX + spread, y: baseY))
                blade.addCurve(to: CGPoint(x: baseX + spread * 1.6 + sway, y: baseY - h),
                               control1: CGPoint(x: baseX + spread - 10, y: baseY - h * 0.35),
                               control2: CGPoint(x: baseX + spread + 10 + sway / 2, y: baseY - h * 0.7))
                let tint = state.health < 0.45 ? Color(hex: "#8D7B4A") : palette[b % 2]
                gc.stroke(blade, with: .color(tint),
                          style: StrokeStyle(lineWidth: plant == .grass ? 3 : 6, lineCap: .round))
                if plant == .coral || plant == .anemone {
                    let tip = CGPoint(x: baseX + spread * 1.6 + sway, y: baseY - h)
                    gc.fill(Path(ellipseIn: CGRect(x: tip.x - 5, y: tip.y - 5, width: 10, height: 10)),
                            with: .color(palette[(b + 1) % 2]))
                }
            }
        }
    }
}

/// Soft slanted beams of light from the surface.
private struct LightRays: View {
    let t: Double
    var body: some View {
        Canvas { gc, canvas in
            for i in 0..<4 {
                let x = canvas.width * (0.15 + 0.25 * Double(i)) + sin(t * 0.3 + Double(i)) * 12
                var ray = Path()
                ray.move(to: CGPoint(x: x, y: 0))
                ray.addLine(to: CGPoint(x: x + 30, y: 0))
                ray.addLine(to: CGPoint(x: x - 20, y: canvas.height))
                ray.addLine(to: CGPoint(x: x - 70, y: canvas.height))
                ray.closeSubpath()
                gc.fill(ray, with: .color(.white.opacity(0.12)))
            }
        }
        .allowsHitTesting(false)
    }
}

/// The sandy bottom with a gentle wave on top.
private struct Sand: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.height * 0.3))
        p.addCurve(to: CGPoint(x: rect.width, y: rect.height * 0.25),
                   control1: CGPoint(x: rect.width * 0.35, y: -rect.height * 0.1),
                   control2: CGPoint(x: rect.width * 0.65, y: rect.height * 0.6))
        p.addLine(to: CGPoint(x: rect.width, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        return p
    }
}
