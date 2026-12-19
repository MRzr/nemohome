import SwiftUI
import NemoCore

/// Nemo's aquarium: it fills up as you do things. Household chores plant seaweed and coral,
/// habit check-ins bring fish friends, shells pile up on the sand and badges add treasures.
/// This week's activity sets how many bubbles rise. Neglect clouds the water, grows algae,
/// droops the plants and sends the fish into hiding. Tap Nemo or a friend to hear them.
struct AquariumCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let state = Aquarium.build(planner: store.planner, memberID: store.me.id, today: store.today,
                                   vacation: store.vacation,
                                   completedChallenges: SeasonalChallenge.completed(rooms: store.rooms, planner: store.planner))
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
                Label(moodText(state), systemImage: state.health >= 0.45 ? "sparkles" : "drop.degreesign")
                    .font(.subheadline)
                    .foregroundStyle(state.health >= 0.45 ? Theme.sea : Color(hex: "#7A8B3C"))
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
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Text("Úkoly doma sázejí rostlinky, návyky přivádějí kamarády, mušle padají na dno a odznaky přidávají poklady. Splněná sezónní výzva dá bonus. Když pár dní nic neuděláš, voda se zakalí a rybky se schovají; přeskočený úkol uškodí jen čtvrtinou.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private func moodText(_ state: AquariumState) -> String {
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
                ZStack(alignment: .topLeading) {
                    // Water and light.
                    LinearGradient(colors: [Color(hex: "#8FDCF8"), Color(hex: "#3A9BDC"), Color(hex: "#2273B5")],
                                   startPoint: .top, endPoint: .bottom)
                    LightRays(t: t).blendMode(.softLight)
                        .opacity(state.health)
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
                        let swim = path(i + 1, t: t, size: size)
                        Text(friend.emoji)
                            .font(.system(size: 26))
                            .scaleEffect(x: swim.goingRight ? -1 : 1, y: 1)
                            .position(swim.point)
                            .onTapGesture { FishSound.play() }
                            .accessibilityLabel(friend.name)
                    }
                    let nemo = path(0, t: t * (0.5 + 0.5 * state.health), size: size)
                    ClownfishShape(size: 46)
                        .scaleEffect(x: nemo.goingRight ? -1 : 1, y: 1)
                        .position(nemo.point)
                        .onTapGesture { FishSound.play() }
                        .accessibilityLabel("Nemo")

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
                            .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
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
