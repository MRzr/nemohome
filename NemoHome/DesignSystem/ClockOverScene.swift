import SwiftUI
import UIKit
import ObjectiveC

/// The clock and battery at the top of the screen: white over the dark scenes, where black could not be read.
/// SwiftUI colours them by light and dark mode only, so the window's first controller is asked instead.
@MainActor
private enum StatusBarClock {
    /// Scenes now under the clock, and whether each needs dark text.
    private static var scenes: [UUID: Bool] = [:]
    private static var style: UIStatusBarStyle = .default
    private static var prepared: Set<ObjectIdentifier> = []

    static func set(_ id: UUID, needsDarkText: Bool?) {
        scenes[id] = needsDarkText
        let wanted: UIStatusBarStyle = scenes.values.first.map { $0 ? .darkContent : .lightContent } ?? .default
        guard wanted != style else { return }
        style = wanted
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                guard let root = window.rootViewController, window.windowLevel == .normal else { continue }
                prepare(type(of: root))
                root.setNeedsStatusBarAppearanceUpdate()
            }
        }
    }

    /// Gives that one controller class its own answer about the clock's colour.
    private static func prepare(_ type: UIViewController.Type) {
        // A plain UIKit class is shared by other windows; the app's own root is always a hosting controller.
        guard type != UIViewController.self, prepared.insert(ObjectIdentifier(type)).inserted else { return }
        let answer: @convention(block) (AnyObject) -> Int = { _ in MainActor.assumeIsolated { style.rawValue } }
        class_replaceMethod(type, #selector(getter: UIViewController.preferredStatusBarStyle),
                            imp_implementationWithBlock(answer), "q@:")
        let noChild: @convention(block) (AnyObject) -> AnyObject? = { _ in nil }
        class_replaceMethod(type, #selector(getter: UIViewController.childForStatusBarStyle),
                            imp_implementationWithBlock(noChild), "@@:")
    }
}

private struct ClockOverScene: ViewModifier {
    let isOver: Bool
    @State private var id = UUID()
    @State private var isShown = false
    /// The closed Duo has the clock in a rail at the side, beside the scene.
    @State private var hasRail = false

    func body(content: Content) -> some View {
        let dark: Bool? = isShown && isOver && !hasRail ? Look.shared.sceneNeedsDarkText : nil
        content
            .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.trailing > 40 } action: { hasRail = $0 }
            .onAppear { isShown = true }
            .onDisappear {
                isShown = false
                StatusBarClock.set(id, needsDarkText: nil)
            }
            .onChange(of: dark, initial: true) { _, dark in StatusBarClock.set(id, needsDarkText: dark) }
    }
}

extension View {
    /// Says that this page has the scene under the clock while `isOver`.
    func clockOverScene(_ isOver: Bool = true) -> some View { modifier(ClockOverScene(isOver: isOver)) }
}
