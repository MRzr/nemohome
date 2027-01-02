import SwiftUI

// The 3D glass look: a slightly see-through surface with a shine at the top, a bright rim that
// catches the light from the top left, a darker lower edge and a soft shadow underneath.
// Text always stands on at least four fifths of solid colour, so it stays easy to read.

private extension ColorScheme {
    /// How strong the white highlights are.
    var shine: Double { self == .dark ? 0.24 : 1 }
    var innerShade: Double { self == .dark ? 0.36 : 0.1 }
}

private func rim(_ scheme: ColorScheme) -> LinearGradient {
    let s = scheme.shine
    return LinearGradient(colors: [.white.opacity(0.95 * s), .white.opacity(0.2 * s), .white.opacity(0.65 * s)],
                          startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct GlassFill<S: InsettableShape, Tint: ShapeStyle>: View {
    let tint: Tint
    let shape: S
    var solid: Double = 0.82
    var lift = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        shape
            .fill(tint.shadow(.inner(color: .black.opacity(scheme.innerShade), radius: 3, x: 0, y: -2)))
            .opacity(reduceTransparency ? 1 : solid)
            .overlay {
                shape.fill(LinearGradient(colors: [.white.opacity(0.5 * scheme.shine), .white.opacity(0)],
                                          startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.5)))
            }
            .overlay { shape.strokeBorder(rim(scheme), lineWidth: 1.2) }
            .shadow(color: .black.opacity(lift ? (scheme == .dark ? 0.35 : 0.13) : 0), radius: 9, y: 6)
    }
}

extension View {
    /// Puts the view on a piece of glass.
    func glass<S: InsettableShape, Tint: ShapeStyle>(_ tint: Tint, in shape: S, solid: Double = 0.82,
                                                     lift: Bool = true) -> some View {
        background { GlassFill(tint: tint, shape: shape, solid: solid, lift: lift) }
    }

    /// A floating button: the system's Liquid Glass where there is one, our glass elsewhere.
    @ViewBuilder func glassButton<S: InsettableShape>(_ tint: Color, in shape: S) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint.opacity(0.85)).interactive(), in: shape)
        } else {
            glass(tint, in: shape, solid: 0.94)
        }
        #else
        glass(tint, in: shape, solid: 0.94)
        #endif
    }
}

// MARK: - Glass cards made of list rows

/// The background of one list row of a card (see `cardRow`).
struct CardRowBackground: View {
    let part: CardRowPart
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if part == .single {
            GlassFill(tint: Theme.card, shape: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous), lift: false)
        } else {
            let top: CGFloat = part == .title ? Theme.corner : 0
            let bottom: CGFloat = part == .bottom ? CardBottom.height : 0
            // Solid, so that no seams show between the rows.
            let shape = UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                               bottomTrailingRadius: bottom, topTrailingRadius: top, style: .circular)
            ZStack {
                shape.fill(Theme.card)
                if part == .title {
                    shape.fill(LinearGradient(colors: [.white.opacity(0.5 * scheme.shine), .white.opacity(0)],
                                              startPoint: .top, endPoint: .bottom))
                }
                CardEdge(top: top, bottom: bottom)
                    .stroke(.white.opacity(0.8 * scheme.shine), lineWidth: 1.2)
                if part == .row { inset }
            }
        }
    }

    /// The row itself lies in a shallow hollow in the glass.
    private var inset: some View {
        let tile = RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous)
        return tile
            .fill(Theme.inset.shadow(.inner(color: .black.opacity(scheme == .dark ? 0.45 : 0.14), radius: 2.5, x: 0, y: 1.5)))
            .overlay {
                tile.strokeBorder(LinearGradient(colors: [.white.opacity(0), .white.opacity(0.75 * scheme.shine)],
                                                 startPoint: .center, endPoint: .bottom), lineWidth: 1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
    }
}

/// The outer edge of a card inside one row: the sides, and the top or the bottom where the card ends.
private struct CardEdge: Shape {
    let top: CGFloat
    let bottom: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: 0.6, dy: 0)
        var path = Path()
        if top > 0 {
            let y = rect.minY + 0.6
            path.move(to: CGPoint(x: r.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: r.minX, y: y + top))
            path.addArc(tangent1End: CGPoint(x: r.minX, y: y), tangent2End: CGPoint(x: r.minX + top, y: y), radius: top)
            path.addLine(to: CGPoint(x: r.maxX - top, y: y))
            path.addArc(tangent1End: CGPoint(x: r.maxX, y: y), tangent2End: CGPoint(x: r.maxX, y: y + top), radius: top)
            path.addLine(to: CGPoint(x: r.maxX, y: rect.maxY))
        } else if bottom > 0 {
            let y = rect.maxY - 0.6, radius = bottom - 0.6
            path.move(to: CGPoint(x: r.minX, y: rect.minY))
            path.addArc(tangent1End: CGPoint(x: r.minX, y: y), tangent2End: CGPoint(x: r.minX + radius, y: y), radius: radius)
            path.addLine(to: CGPoint(x: r.maxX - radius, y: y))
            path.addArc(tangent1End: CGPoint(x: r.maxX, y: y), tangent2End: CGPoint(x: r.maxX, y: y - radius), radius: radius)
            path.addLine(to: CGPoint(x: r.maxX, y: rect.minY))
        } else {
            path.move(to: CGPoint(x: r.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: r.minX, y: rect.maxY))
            path.move(to: CGPoint(x: r.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: r.maxX, y: rect.maxY))
        }
        return path
    }
}
