import SwiftUI
import UIKit
import NemoCore
import os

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
        /// The lighthouse, the windmill and other things there should be only one of, even on the widest screen.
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
    init(file: SceneFile, image: CGImage) {
        self.file = file
        self.image = image
    }
}

/// Reads and decodes scenes off the main thread; keeps the last one (with its sides) ready.
actor SceneLoader {
    static let shared = SceneLoader()
    private var kept: [String: LoadedScene] = [:]
    private var loading: [String: Task<LoadedScene?, Never>] = [:]
    static let log = Logger(subsystem: "cz.nemohome.app", category: "scene")

    /// Several scenes are read at once, each only one time however many tabs ask for it.
    func scene(_ name: String) async -> LoadedScene? {
        if let scene = kept[name] { return scene }
        if let task = loading[name] { return await task.value }
        let task = Task.detached(priority: .userInitiated) { Self.read(name) }
        loading[name] = task
        let scene = await task.value
        loading[name] = nil
        guard let scene else { return nil }
        kept = kept.filter { Self.base($0.key) == Self.base(name) }
        kept[name] = scene
        return scene
    }

    private static func read(_ name: String) -> LoadedScene? {
        let start = ContinuousClock.now
        guard let file = SceneFile.load(name),
              let path = Bundle.main.path(forResource: "scene-" + name, ofType: "webp"),
              let picture = UIImage(contentsOfFile: path),
              let image = (picture.preparingForDisplay() ?? picture).cgImage else { return nil }
        log.notice("\(name, privacy: .public) read in \(String(describing: ContinuousClock.now - start), privacy: .public)")
        return LoadedScene(file: file, image: image)
    }

    /// The landscape left and right of the scene, drawn for screens wider than the scene itself.
    func sides(_ name: String) async -> (left: LoadedScene, right: LoadedScene)? {
        async let first = scene(name + "-l")
        async let second = scene(name + "-r")
        guard let left = await first, let right = await second else { return nil }
        return (left, right)
    }

    private static func base(_ name: String) -> String {
        name.hasSuffix("-l") || name.hasSuffix("-r") ? String(name.dropLast(2)) : name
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
    /// How much it may grow to fill a slightly wider view, instead of adding the landscape at the sides.
    var enlarging: CGFloat = 1.25

    /// Dnes: nearly all of it, with the sky for the greeting.
    static let hero = SceneFraming(height: 372, bottom: 430)
    /// The card on Dnes on its side and on iPad.
    static let card = SceneFraming(height: 215, bottom: 430)
    /// Headers of the other tabs: Nemo under the clock and the buttons, the ground below him for the title.
    static func header(_ environment: SceneEnvironment, low: Bool) -> SceneFraming {
        // The whole mountain, with its summit below the clock.
        if environment == .fudzi, !low { return SceneFraming(height: 258, bottom: 378, enlarging: 1.06) }
        // Deep water under the clock, which is white; the shallows are pale.
        if environment == .lotos, !low { return SceneFraming(height: 262, bottom: 386, enlarging: 1.06) }
        return low ? SceneFraming(height: 135, bottom: nemoBottom(environment) + 40, enlarging: 1.06)
            : SceneFraming(height: 231, bottom: nemoBottom(environment) + 55, enlarging: 1.06)
    }

    /// Where Nemo ends in each drawing.
    private static func nemoBottom(_ environment: SceneEnvironment) -> CGFloat {
        switch environment {
        case .utes: 323
        case .jezero: 352
        case .zatoka: 330
        case .jezirko: 338
        case .fudzi: 326
        case .perly: 334
        case .lotos: 340
        }
    }
}

final class SceneUIView: UIView {
    /// Holds the scene (0) and, on wide screens, the landscape to the left (-1, -2…) and right (1, 2…).
    private let stage = CALayer()
    private var parts = 0...0
    private var partLayers: [(index: Int, layer: CALayer)] = []
    /// What is left out at both sides of every part: the pieces end softly there.
    private static let trim: CGFloat = 1.5
    /// From one part to the next, in the drawing's points.
    private var pitch = SceneFile.size.width - 2 * trim
    var framing = SceneFraming.hero {
        didSet { if framing != oldValue { setNeedsLayout() } }
    }
    private var shown: String?
    private var moving = true
    private var scene: LoadedScene?
    private var sides: (left: LoadedScene, right: LoadedScene)?
    private var loading: Task<Void, Never>?
    private var loadingSides: Task<Void, Never>?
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
        // A little too narrow: enlarge. Much too narrow (iPad, unfolded or turned iPhone): the
        // landscape goes on at the sides, so the sky and Nemo are never cut off.
        if fitting > scale && fitting < scale * framing.enlarging { scale = fitting }
        let width = size.width * scale
        var x = (bounds.width - width) / 2
        var left = 0, right = 0
        if width < bounds.width - 0.5 {
            // Parts meet exactly between two pixels; anything else shows as a thin line.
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
        if parts != -left...right {
            parts = -left...right
            rebuild()
        } else {
            placeParts()
        }
        CATransaction.commit()
        loadSidesIfNeeded()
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
        loadingSides?.cancel()
        loadingSides = nil
        let asked = ContinuousClock.now
        loading = Task(priority: .userInitiated) { [weak self] in
            let loaded = await SceneLoader.shared.scene(name)
            var sides: (left: LoadedScene, right: LoadedScene)?
            // The first scene is drawn as soon as its middle is ready; a change of scene waits for all of it.
            if let self, self.scene != nil, self.parts.count > 1 { sides = await SceneLoader.shared.sides(name) }
            guard !Task.isCancelled, let self, self.shown == name, let loaded else { return }
            let fade = CATransition()
            fade.type = .fade
            fade.duration = self.scene == nil ? 0.25 : 0.8
            self.layer.add(fade, forKey: "scene")
            self.scene = loaded
            self.sides = sides
            self.rebuild()
            self.loadSidesIfNeeded()
            SceneLoader.log.notice("\(name, privacy: .public) drawn after \(String(describing: ContinuousClock.now - asked), privacy: .public)")
        }
    }

    /// Only wide views need the sides: on a narrow phone they are never read.
    private func loadSidesIfNeeded() {
        guard parts.count > 1, scene != nil, sides == nil, loadingSides == nil, let name = shown else { return }
        loadingSides = Task { [weak self] in
            let sides = await SceneLoader.shared.sides(name)
            guard !Task.isCancelled, let self, self.shown == name else { return }
            self.loadingSides = nil
            guard let sides else { return }
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.25
            self.layer.add(fade, forKey: "scene")
            self.sides = sides
            self.rebuild()
        }
    }

    /// Side by side; every part is drawn so that it goes on exactly where its neighbour ends.
    private func placeParts() {
        guard partLayers.count > 1 else { return }
        for (index, layer) in partLayers {
            layer.bounds = CGRect(x: Self.trim, y: 0, width: pitch, height: SceneFile.size.height)
            layer.position = CGPoint(x: Self.trim + CGFloat(index) * pitch, y: 0)
        }
    }

    private func rebuild() {
        guard let scene else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stage.sublayers?.forEach { $0.removeFromSuperlayer() }
        nemo = nil
        nemoPieces = []
        partLayers = []
        for index in parts {
            guard let drawn = index == 0 ? scene : index < 0 ? sides?.left : sides?.right else { continue }
            let part = CALayer()
            part.anchorPoint = .zero
            part.bounds = CGRect(origin: .zero, size: SceneFile.size)
            // Side by side, nothing may reach over into the neighbour.
            part.masksToBounds = parts.count > 1
            // On the widest screens the side parts go round again, without the lighthouse and such.
            let nodes = abs(index) > 1 ? drawn.file.nodes.filter { $0.once != true } : drawn.file.nodes
            stage.addSublayer(part)
            partLayers.append((index, part))
            build(nodes, in: part, scene: drawn, insideNemo: false)
        }
        placeParts()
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
