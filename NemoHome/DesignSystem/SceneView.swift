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
    init(file: SceneFile, image: CGImage) { self.file = file; self.image = image }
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
        let scene = LoadedScene(file: file, image: image)
        last = (name, scene)
        return scene
    }
}

/// The moving scene at the top of Dnes. Everything is animated by Core Animation, so it costs the
/// app almost nothing. With Reduce Motion the scene stands still.
struct SceneView: UIViewRepresentable {
    let environment: SceneEnvironment
    let time: DayTime
    /// Goes up with every tap on Nemo: he does a somersault.
    var pokes = 0
    var isSick = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeUIView(context: Context) -> SceneUIView { SceneUIView() }

    func updateUIView(_ view: SceneUIView, context: Context) {
        view.backgroundColor = UIColor(Color.dynamic(light: LookPalette.of(time).sky, dark: LookPalette.of(time).sky))
        view.show(Look.sceneName(environment, time), moving: !reduceMotion)
        view.poke(pokes)
        view.setSick(isSick)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SceneUIView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: SceneFile.size)
    }
}

final class SceneUIView: UIView {
    private let stage = CALayer()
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
        stage.bounds = CGRect(origin: .zero, size: SceneFile.size)
        layer.addSublayer(stage)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Fills the whole view; whatever doesn't fit is cut from the sky (Nemo is near the bottom).
        let scale = max(bounds.width / SceneFile.size.width, bounds.height / SceneFile.size.height)
        guard scale > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.setAffineTransform(CGAffineTransform(scaleX: scale, y: scale))
        stage.position = CGPoint(x: (bounds.width - SceneFile.size.width * scale) / 2,
                                 y: bounds.height - SceneFile.size.height * scale)
        CATransaction.commit()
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

    private func rebuild() {
        guard let scene else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.sublayers?.forEach { $0.removeFromSuperlayer() }
        nemo = nil
        nemoPieces = []
        build(scene.file.nodes, in: stage, scene: scene, insideNemo: false)
        CATransaction.commit()
        if isSick {
            isSick = false
            setSick(true)
        }
    }

    private func build(_ nodes: [SceneFile.Node], in parent: CALayer, scene: LoadedScene, insideNemo: Bool) {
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
                build(children, in: group, scene: scene, insideNemo: insideNemo)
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

/// A still, wide cut of the scene: headers of the other tabs and the previews in Settings.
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
    /// The tab's header: its name over a still strip of the chosen scene.
    func sceneHeader(_ title: String) -> some View { modifier(SceneHeader(title: title)) }
}

private struct SceneHeader: ViewModifier {
    let title: String
    @Environment(\.verticalSizeClass) private var height

    func body(content: Content) -> some View {
        let look = Look.shared
        let low = height == .compact
        let shade: Color = look.sceneNeedsDarkText ? .white : Color(hex: "#141A3C")
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                Text(title)
                    .font(.serif(low ? 30 : 42, relativeTo: .largeTitle))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(look.sceneText)
                    .shadow(color: shade.opacity(0.55), radius: 6, y: 1)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.bottom, low ? 6 : 16)
                    .background {
                        SceneStrip(environment: look.environment, time: look.time)
                            .overlay {
                                // Strong enough for the title over flowers, corals and the cottage.
                                LinearGradient(stops: [.init(color: shade.opacity(0.7), location: 0),
                                                       .init(color: shade.opacity(0.62), location: 0.35),
                                                       .init(color: shade.opacity(0), location: 0.75)],
                                               startPoint: .leading, endPoint: .trailing)
                            }
                            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: low ? 20 : 34,
                                                              bottomTrailingRadius: low ? 20 : 34, style: .continuous))
                            .ignoresSafeArea(edges: [.top, .horizontal])
                            .allowsHitTesting(false)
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
