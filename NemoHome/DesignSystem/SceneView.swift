import SwiftUI
import UIKit
import NemoCore

/// A scene prepared by tools/scenes: one picture with all the pieces, and a JSON that says where
/// each piece goes and how it moves. Coordinates are the drawing's own 390 × 430 points.
struct SceneFile: Decodable, Sendable {
    /// A piece of the picture (`src` → `at`), a clipped group (`clip`) or a moving group (`cycle`…).
    struct Node: Decodable, Sendable {
        var src: [CGFloat]?
        var at: [CGFloat]?
        var clip: CGFloat?
        var cycle: Double?
        var phase: Double?
        var matrices: [[CGFloat]]?
        var opacities: [Double]?
        var nemo: Bool?
        /// The moon and glows that must not repeat in the mirrored copies.
        var once: Bool?
        var children: [Node]?

        /// Where the node's pieces are while nothing moves.
        var restFrame: CGRect {
            if let at, at.count == 4 { return CGRect(x: at[0], y: at[1], width: at[2], height: at[3]) }
            return (children ?? []).reduce(CGRect.null) { $0.union($1.restFrame) }
        }
        var hasNemoInside: Bool { (children ?? []).contains { $0.nemo == true || $0.hasNemoInside } }
    }

    static let size = CGSize(width: 390, height: 430)
    let atlas: [CGFloat]
    let nodes: [Node]

    static func load(_ name: String, bundle: Bundle = .main) -> SceneFile? {
        guard let url = bundle.url(forResource: "scene-" + name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SceneFile.self, from: data)
    }
}

final class LoadedScene: @unchecked Sendable {
    let file: SceneFile
    let image: CGImage
    /// The sky from two scene widths to the left to two to the right, where the scene has a sun.
    let sides: CGImage?
    init(file: SceneFile, image: CGImage, sides: CGImage?) {
        self.file = file
        self.image = image
        self.sides = sides
    }
}

/// Reads and decodes scenes off the main thread; keeps the last one ready.
actor SceneLoader {
    static let shared = SceneLoader()
    private var last: (name: String, scene: LoadedScene)?

    func scene(_ name: String) -> LoadedScene? {
        if let last, last.name == name { return last.scene }
        guard let file = SceneFile.load(name),
              let path = Bundle.main.path(forResource: "scene-" + name, ofType: "webp"),
              let picture = UIImage(contentsOfFile: path),
              let image = (picture.preparingForDisplay() ?? picture).cgImage else { return nil }
        let sides = Bundle.main.path(forResource: "sides-" + name, ofType: "webp").flatMap { UIImage(contentsOfFile: $0)?.cgImage }
        let scene = LoadedScene(file: file, image: image, sides: sides)
        last = (name, scene)
        return scene
    }
}

/// The moving scene at the top of every tab. Everything is animated by Core Animation, so it costs the
/// app almost nothing. With Reduce Motion the scene stands still.
struct SceneView: UIViewRepresentable {
    let environment: SceneEnvironment
    let time: DayTime
    /// Goes up with every tap on Nemo: he does a somersault.
    var pokes = 0
    var isSick = false
    var framing = SceneFraming.hero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeUIView(context: Context) -> SceneUIView { SceneUIView() }

    func updateUIView(_ view: SceneUIView, context: Context) {
        view.backgroundColor = UIColor(Color.dynamic(light: LookPalette.of(time).sky, dark: LookPalette.of(time).sky))
        view.framing = framing
        view.show(Look.sceneName(environment, time), moving: !reduceMotion)
        view.poke(pokes)
        view.setSick(isSick)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SceneUIView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: SceneFile.size)
    }
}

/// Which part of the drawing a view shows, in the drawing's own points.
struct SceneFraming: Equatable {
    /// How much of its height is visible, and where the visible part ends.
    let height: CGFloat
    let bottom: CGFloat
    /// How much it may grow to fill a slightly wider view, instead of adding mirrored copies.
    var enlarging: CGFloat = 1.25

    /// Dnes: nearly all of it, with the sky for the greeting.
    static let hero = SceneFraming(height: 372, bottom: 430)
    /// The card on Dnes on its side and on iPad.
    static let card = SceneFraming(height: 215, bottom: 430)
    /// Headers of the other tabs: Nemo under the clock and the buttons, the ground below him for the title.
    static func header(_ environment: SceneEnvironment, low: Bool) -> SceneFraming {
        low ? SceneFraming(height: 135, bottom: nemoBottom(environment) + 40, enlarging: 1.06)
            : SceneFraming(height: 231, bottom: nemoBottom(environment) + 55, enlarging: 1.06)
    }

    /// Where Nemo ends in each drawing.
    private static func nemoBottom(_ environment: SceneEnvironment) -> CGFloat {
        switch environment {
        case .utes: 323
        case .jezero: 352
        case .zatoka: 330
        case .jezirko: 338
        }
    }
}

final class SceneUIView: UIView {
    /// Holds the scene and, on wide screens, its mirrored copies (without Nemo) at the sides.
    private let stage = CALayer()
    private var copies = 0...0
    private var copyLayers: [(index: Int, scene: CALayer, sky: CALayer?)] = []
    /// What is left out at both sides of every copy: the pieces end softly there.
    private static let trim: CGFloat = 1.5
    /// From one copy to the next, in the drawing's points.
    private var pitch = SceneFile.size.width - 2 * trim
    var framing = SceneFraming.hero {
        didSet { if framing != oldValue { setNeedsLayout() } }
    }
    private var shown: String?
    private var moving = true
    private var scene: LoadedScene?
    private var loading: Task<Void, Never>?
    /// Holds Nemo's pieces, turning around his middle.
    private var nemo: CALayer?
    private var nemoPieces: [CALayer] = []
    private var pokes = 0
    private var isSick = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        stage.anchorPoint = .zero
        layer.addSublayer(stage)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let size = SceneFile.size
        var scale = bounds.height / framing.height
        let fitting = bounds.width / size.width
        // A little too narrow: enlarge. Much too narrow (iPad, unfolded or turned iPhone): mirrored
        // copies continue the landscape at the sides, so the sky and Nemo are never cut off.
        if fitting > scale && fitting < scale * framing.enlarging { scale = fitting }
        let width = size.width * scale
        var x = (bounds.width - width) / 2
        var left = 0, right = 0
        if width < bounds.width - 0.5 {
            // Copies meet exactly between two pixels; anything else shows as a thin line.
            let pixel = 1 / max(1, traitCollection.displayScale)
            let step = ((size.width - 2 * Self.trim) * scale / pixel).rounded() * pixel
            x = min(bounds.width - width, max(0, bounds.width * 0.62 - 245 * scale))
            let edge = ((x + Self.trim * scale) / pixel).rounded() * pixel
            x = edge - Self.trim * scale
            pitch = step / scale
            left = max(0, Int((edge / step).rounded(.up)))
            right = max(0, Int(((bounds.width - edge - step) / step).rounded(.up)))
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.setAffineTransform(CGAffineTransform(scaleX: scale, y: scale))
        stage.position = CGPoint(x: x, y: bounds.height - framing.bottom * scale)
        if copies != -left...right {
            copies = -left...right
            rebuild()
        } else {
            placeCopies()
        }
        CATransaction.commit()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Coming back from another tab or screen: start the movement again in case it was dropped.
        if window != nil { rebuild() }
    }

    func show(_ name: String, moving: Bool) {
        if name == shown {
            if moving != self.moving {
                self.moving = moving
                rebuild()
            }
            return
        }
        shown = name
        self.moving = moving
        loading?.cancel()
        loading = Task { [weak self] in
            let loaded = await SceneLoader.shared.scene(name)
            guard !Task.isCancelled, let self, self.shown == name, let loaded else { return }
            let fade = CATransition()
            fade.type = .fade
            fade.duration = self.scene == nil ? 0.25 : 0.8
            self.layer.add(fade, forKey: "scene")
            self.scene = loaded
            self.rebuild()
        }
    }

    /// Puts the copies side by side, every other one mirrored, so the landscape goes on without a seam.
    private func placeCopies() {
        guard copyLayers.count > 1 else { return }
        let height = SceneFile.size.height, all = SceneFile.size.width * 5
        for (index, scene, sky) in copyLayers {
            let x = Self.trim + CGFloat(index) * pitch
            scene.bounds = CGRect(x: Self.trim, y: 0, width: pitch, height: height)
            scene.position = CGPoint(x: index.isMultiple(of: 2) ? x : x + pitch, y: 0)
            let shown = min(2, max(-2, index))
            sky?.frame = CGRect(x: x, y: 0, width: pitch, height: height)
            sky?.contentsRect = CGRect(x: (2 * SceneFile.size.width + Self.trim + CGFloat(shown) * pitch) / all, y: 0,
                                       width: pitch / all, height: 1)
        }
    }

    private func rebuild() {
        guard let scene else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.sublayers?.forEach { $0.removeFromSuperlayer() }
        nemo = nil
        nemoPieces = []
        copyLayers = []
        for index in copies {
            let copy = CALayer()
            copy.anchorPoint = .zero
            copy.bounds = CGRect(origin: .zero, size: SceneFile.size)
            // Side by side, nothing may reach over into the neighbour.
            copy.masksToBounds = copies.count > 1
            if !index.isMultiple(of: 2) { copy.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1)) }
            var sideSky: CALayer?
            var nodes = scene.file.nodes
            if index != 0 {
                nodes.removeAll { $0.once == true }
                if let sides = scene.sides, !nodes.isEmpty {
                    // Plain sky with the sun's rays instead of the first piece (sky and sun).
                    nodes.removeFirst()
                    let sky = CALayer()
                    sky.contents = sides
                    stage.addSublayer(sky)
                    sideSky = sky
                }
            }
            stage.addSublayer(copy)
            copyLayers.append((index, copy, sideSky))
            build(nodes, in: copy, scene: scene, insideNemo: false, withNemo: index == 0)
        }
        placeCopies()
        CATransaction.commit()
        if isSick {
            isSick = false
            setSick(true)
        }
    }

    private func build(_ nodes: [SceneFile.Node], in parent: CALayer, scene: LoadedScene, insideNemo: Bool, withNemo: Bool = true) {
        let atlas = scene.file.atlas
        for node in nodes {
            if let src = node.src, src.count == 4, atlas.count == 2 {
                let piece = CALayer()
                piece.frame = node.restFrame
                piece.contents = scene.image
                piece.contentsRect = CGRect(x: src[0] / atlas[0], y: src[1] / atlas[1],
                                            width: src[2] / atlas[0], height: src[3] / atlas[1])
                parent.addSublayer(piece)
                if insideNemo { nemoPieces.append(piece) }
                continue
            }
            if !withNemo && node.nemo == true && !node.hasNemoInside { continue }
            let group = CALayer()
            group.anchorPoint = .zero
            group.bounds = CGRect(origin: .zero, size: SceneFile.size)
            group.position = .zero
            if let clip = node.clip {
                group.bounds.size.height = clip
                group.masksToBounds = true
            }
            if moving { animate(group, by: node) }
            parent.addSublayer(group)
            let children = node.children ?? []
            if node.nemo == true && !node.hasNemoInside {
                let frame = node.restFrame
                let turning = CALayer()
                turning.bounds = frame
                turning.position = CGPoint(x: frame.midX, y: frame.midY)
                group.addSublayer(turning)
                nemo = turning
                build(children, in: turning, scene: scene, insideNemo: true)
            } else {
                build(children, in: group, scene: scene, insideNemo: insideNemo, withNemo: withNemo)
            }
        }
    }

    private func animate(_ layer: CALayer, by node: SceneFile.Node) {
        guard let cycle = node.cycle, cycle > 0 else { return }
        func run(_ keyPath: String, _ values: [Any]) {
            let animation = CAKeyframeAnimation(keyPath: keyPath)
            animation.values = values
            animation.duration = cycle
            animation.timeOffset = node.phase ?? 0
            animation.repeatCount = .infinity
            animation.calculationMode = .linear
            // Keeps moving after the app comes back from the background.
            animation.isRemovedOnCompletion = false
            layer.add(animation, forKey: keyPath)
        }
        if let matrices = node.matrices {
            run("transform", matrices.filter { $0.count == 6 }.map { m in
                NSValue(caTransform3D: CATransform3DMakeAffineTransform(
                    CGAffineTransform(a: m[0], b: m[1], c: m[2], d: m[3], tx: m[4], ty: m[5])))
            })
        }
        if let opacities = node.opacities {
            run("opacity", opacities.map { NSNumber(value: $0) })
        }
    }

    // MARK: Playing with Nemo

    func poke(_ count: Int) {
        guard count != pokes else { return }
        pokes = count
        guard moving, count > 0, let nemo else { return }
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.fromValue = 0
        turn.toValue = -2 * Double.pi
        turn.duration = 0.8
        turn.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        nemo.add(turn, forKey: "turn")
    }

    /// Tapped too much: Nemo goes green and wobbles until he feels better.
    func setSick(_ sick: Bool) {
        guard sick != isSick else { return }
        isSick = sick
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for piece in nemoPieces {
            piece.sublayers?.forEach { $0.removeFromSuperlayer() }
            guard sick else { continue }
            let green = CALayer()
            green.frame = piece.bounds
            green.backgroundColor = UIColor(red: 0.45, green: 0.72, blue: 0.2, alpha: 0.5).cgColor
            let mask = CALayer()
            mask.frame = green.bounds
            mask.contents = piece.contents
            mask.contentsRect = piece.contentsRect
            green.mask = mask
            piece.addSublayer(green)
        }
        CATransaction.commit()
        if sick && moving {
            let wobble = CABasicAnimation(keyPath: "transform.rotation.z")
            wobble.fromValue = -0.22
            wobble.toValue = 0.22
            wobble.duration = 0.18
            wobble.autoreverses = true
            wobble.repeatCount = 9
            nemo?.add(wobble, forKey: "wobble")
        }
    }
}

// MARK: - Still strips

/// A still, wide cut of the scene: the previews in Settings.
struct SceneStrip: View {
    let environment: SceneEnvironment
    let time: DayTime

    var body: some View {
        Color.dynamic(light: LookPalette.of(time).sky, dark: LookPalette.of(time).sky)
            .overlay {
                if let image = Self.image(Look.sceneName(environment, time)) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }

    @MainActor private static let cache = NSCache<NSString, UIImage>()

    @MainActor static func image(_ name: String) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }
        guard let path = Bundle.main.path(forResource: "strip-" + name, ofType: "webp"),
              let image = UIImage(contentsOfFile: path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }
}

extension View {
    /// The tab's header: its name under Nemo in the same living scene as on Dnes.
    func sceneHeader(_ title: String) -> some View { modifier(SceneHeader(title: title)) }
}

private struct SceneHeader: ViewModifier {
    let title: String
    @Environment(\.verticalSizeClass) private var height
    @State private var nemo = NemoTaps()

    func body(content: Content) -> some View {
        let look = Look.shared
        let low = height == .compact
        let shade = Color(hex: "#141A3C")
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                Text(title)
                    .font(.serif(low ? 30 : 42, relativeTo: .largeTitle))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .foregroundStyle(.white)
                    .shadow(color: shade.opacity(0.6), radius: 5, y: 1)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 20)
                    .padding(.bottom, low ? 2 : 8)
                    .frame(maxWidth: .infinity, minHeight: low ? 46 : 122, alignment: .bottomLeading)
                    .contentShape(Rectangle())
                    .onTapGesture { nemo.tap() }
                    .sensoryFeedback(.impact(flexibility: .soft), trigger: nemo.pokes)
                    .background {
                        let shape = UnevenRoundedRectangle(bottomLeadingRadius: low ? 20 : 34,
                                                           bottomTrailingRadius: low ? 20 : 34, style: .continuous)
                        SceneView(environment: look.environment, time: look.time, pokes: nemo.pokes, isSick: nemo.isSick,
                                  framing: .header(look.environment, low: low))
                            .overlay {
                                // The ground gets darker under the title, so the white name is readable everywhere.
                                LinearGradient(stops: [.init(color: shade.opacity(0), location: 0.5),
                                                       .init(color: shade.opacity(0.64), location: 0.76),
                                                       .init(color: shade.opacity(0.72), location: 1)],
                                               startPoint: .top, endPoint: .bottom)
                            }
                            .clipShape(shape)
                            .shadow(color: .black.opacity(0.16), radius: 9, y: 5)
                            .ignoresSafeArea(edges: [.top, .horizontal])
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .padding(.bottom, 10)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // The name is in the strip, so the bar itself stays empty.
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
            }
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbarColorScheme(look.sceneNeedsDarkText ? .light : .dark, for: .navigationBar)
    }
}
