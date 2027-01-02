import SwiftUI
import UIKit
import ObjectiveC

/// The clock and battery at the top of the screen: white over the dark scenes, where black could not be read.
/// SwiftUI colours them by light and dark mode only, so the window's first controller is asked instead.
@MainActor
private enum StatusBarClock {
    /// Scenes now under the clock, and whether each needs dark text.
    private static var scenes: [UUID: Bool] = [:]
    /// Full-screen pages in their own colour, whatever light or dark mode is on.
    private static var pages: [UUID: Bool] = [:]
    private static var prepared: Set<ObjectIdentifier> = []

    static func set(_ id: UUID, needsDarkText: Bool?) {
        guard scenes[id] != needsDarkText else { return }
        scenes[id] = needsDarkText
        refresh()
    }

    static func setPage(_ id: UUID, needsDarkText: Bool?) {
        guard pages[id] != needsDarkText else { return }
        pages[id] = needsDarkText
        refreshAfterMove()
    }

    /// Now and once more when a sheet has finished sliding in or out.
    static func refreshAfterMove() {
        refresh()
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            refresh()
        }
    }

    private static func refresh() {
        for root in roots {
            for controller in [root] + covers(of: root) {
                prepare(type(of: controller))
                controller.setNeedsStatusBarAppearanceUpdate()
            }
        }
    }

    private static var roots: [UIViewController] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).filter { $0.windowLevel == .normal }.compactMap(\.rootViewController)
    }

    /// Sheets and full-screen pages over the app, without those that are just closing.
    private static func covers(of root: UIViewController) -> [UIViewController] {
        var found: [UIViewController] = []
        var next = root.presentedViewController
        while let controller = next, !controller.isBeingDismissed {
            found.append(controller)
            next = controller.presentedViewController
        }
        return found
    }

    /// Whether a sheet or page reaches up under the clock (unfolded Duo, full-screen pages). On an ordinary
    /// iPhone a sheet ends below it and the scene is still behind the clock.
    private static func isCovered(_ root: UIViewController) -> Bool {
        guard let window = root.viewIfLoaded?.window else { return false }
        // The corner with the battery; on the unfolded Duo the clock is there too.
        let corner = CGPoint(x: window.bounds.maxX - 70, y: 24)
        return covers(of: root).contains { controller in
            guard !(controller is UIAlertController), let view = controller.viewIfLoaded, view.window != nil else { return false }
            return view.convert(view.bounds, to: window).contains(corner)
        }
    }

    private static var style: UIStatusBarStyle {
        func style(_ dark: Bool) -> UIStatusBarStyle { dark ? .darkContent : .lightContent }
        if let page = pages.values.first { return style(page) }
        if roots.contains(where: isCovered) { return .default }
        return scenes.values.first.map(style) ?? .default
    }

    /// Gives that one controller class its own answer about the clock's colour.
    private static func prepare(_ type: UIViewController.Type) {
        // UIKit's own classes (camera, pickers) are left alone; the app's pages are always hosting controllers.
        guard String(describing: type).contains("HostingController"), prepared.insert(ObjectIdentifier(type)).inserted else { return }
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

/// A full-screen page in its own colour.
private struct ClockOverPage: ViewModifier {
    let needsDarkText: Bool
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { StatusBarClock.setPage(id, needsDarkText: needsDarkText) }
            .onDisappear { StatusBarClock.setPage(id, needsDarkText: nil) }
    }
}

/// On the background of every page: when it appears in a sheet that reaches under the clock, the clock
/// takes the colour for the page instead of the scene behind it.
private struct RefreshesClock: ViewModifier {
    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in StatusBarClock.refreshAfterMove() }
            .onAppear { StatusBarClock.refreshAfterMove() }
            .onDisappear { StatusBarClock.refreshAfterMove() }
    }
}

extension View {
    /// The clock on a full-screen page whose colour doesn't follow light and dark mode.
    func clockOverPage(needsDarkText: Bool) -> some View { modifier(ClockOverPage(needsDarkText: needsDarkText)) }

    /// For page backgrounds.
    func refreshesClock() -> some View { modifier(RefreshesClock()) }

    /// Says that this page has the scene under the clock while `isOver`.
    func clockOverScene(_ isOver: Bool = true) -> some View { modifier(ClockOverScene(isOver: isOver)) }
}
