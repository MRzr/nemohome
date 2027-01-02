import SwiftUI
import NemoCore

@main
struct NemoHomeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Look.registerFonts()
        Look.applyControlAppearance()
        // The scene is read while the rest of the app starts, so it is there with the first page.
        let scene = Look.sceneName(Look.shared.environment, Look.shared.time)
        Task.detached(priority: .userInitiated) { _ = await SceneLoader.shared.scene(scene) }
    }

    var body: some Scene {
        WindowGroup {
            ThemedRoot()
                .environment(store)
                .environment(\.locale, CzechFormat.locale)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Look.shared.refresh()
                store.refreshDay()
            }
        }
    }
}

/// Colours the whole app by the time of day: morning, day, sunset and night take turns by the clock.
private struct ThemedRoot: View {
    @AppStorage("appearance") private var appearance: Appearance = .byTime
    private static let minute = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        RootView()
            .tint(Theme.accent)
            .preferredColorScheme(appearance.colorScheme)
            .onReceive(Self.minute) { _ in Look.shared.refresh() }
    }
}

enum AppTab: Hashable {
    case today, home, shopping, goals, more
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var tab: AppTab = .today
    @State private var quickAdd: NewItemRequest?
    @AppStorage("shoppingBadge") private var shoppingBadge = true
    @AppStorage(AppFeature.shopping.key) private var shoppingOn = true
    @AppStorage(AppFeature.loyaltyCards.key) private var cardsOn = true
    @AppStorage(AppFeature.goals.key) private var goalsOn = true
    @AppStorage(AppFeature.shakeAquarium.key) private var shakeOn = true
    @State private var shaking = false
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Dnes", systemImage: "sun.max.fill", value: AppTab.today) { TodayView(openShopping: { tab = .shopping }) }
            Tab("Domov", systemImage: "house.fill", value: AppTab.home) { HomeView() }
            if shoppingOn {
                Tab("Nákup", systemImage: "cart.fill", value: AppTab.shopping) { ShoppingView() }
                    .badge(shoppingBadge ? store.shopping.filter(\.isOnList).count : 0)
            } else if cardsOn {
                // Cards without the shopping list get a tab of their own.
                Tab("Karty", systemImage: "wallet.pass.fill", value: AppTab.shopping) { LoyaltyCardsTab() }
            }
            if goalsOn {
                Tab("Cíle", systemImage: "target", value: AppTab.goals) { GoalsView(showsStatisticsButton: true) }
                    .badge(Goals.due(store.visibleGoals, today: store.today).count)
            }
            // Settings and everything without a tab of its own (habits, occasions, …); at most 5 tabs.
            Tab("Další", systemImage: "ellipsis.circle.fill", value: AppTab.more) { MoreView() }
        }
        // iPad: tabs at the top that can turn into a sidebar; iPhone keeps the tab bar.
        .tabViewStyle(.sidebarAdaptable)
        .onChange(of: shoppingOn || cardsOn) { _, any in if !any && tab == .shopping { tab = .today } }
        .onChange(of: goalsOn) { _, on in if !on && tab == .goals { tab = .today } }
        // Bubbles in the background pop when tapped (alongside whatever else the tap does).
        // A UIKit recogniser on the window: a SwiftUI tap gesture here swallowed taps on list
        // NavigationLinks (Další, Nastavení, …).
        .background(BubbleTapCatcher())
        .environment(\.addItem, AddItemAction { quickAdd = NewItemRequest(date: $0) })
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                // Right at the bottom, just above the tab bar (iPad: tabs are on top).
                ToastView(toast: toast) { store.undo() }
                    .padding(.bottom, isPad ? 20 : 56)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: toast.id) {
                        // Long enough to read it, think and reach for "Zpět".
                        try? await Task.sleep(for: .seconds(toast.canUndo ? 8 : 4))
                        if store.toast?.id == toast.id {
                            withAnimation { store.toast = nil }
                        }
                    }
            }
        }
        .animation(.spring(duration: 0.3), value: store.toast)
        // Shake the phone: a storm in Nemo's aquarium.
        .overlay {
            if shaking {
                ShakeAquariumOverlay { withAnimation(.easeOut(duration: 0.25)) { shaking = false } }
                    .transition(.opacity)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .nemoDeviceShaken)) { _ in
            if shakeOn && !shaking { shaking = true }
        }
        .sensoryFeedback(.success, trigger: store.successTick)
        .task {
            await NotificationScheduler.requestPermission()
            store.scheduleNotifications()
        }
        .sheet(isPresented: Binding(get: { store.pendingShoppingImport != nil },
                                    set: { if !$0 { store.pendingShoppingImport = nil } })) {
            ShoppingImportSheet(initialText: store.pendingShoppingImport ?? "")
        }
        .onChange(of: store.pendingShoppingImport != nil) { _, shared in if shared && shoppingOn { tab = .shopping } }
        .sheet(item: Binding(get: { store.openGoalCheckIn }, set: { store.openGoalCheckIn = $0 })) { goal in
            GoalCheckInSheet(goal: goal)
        }
        .fullScreenCover(item: Binding(
            get: { store.openCardID.flatMap { id in store.loyaltyCards.first { $0.id == id } } },
            set: { if $0 == nil { store.openCardID = nil } })) { card in
            LoyaltyCardDetail(card: card)
        }
        .sheet(isPresented: Binding(get: { store.needsIdentity }, set: { _ in })) {
            WhoAmIView()
        }
        .confirmationDialog("Kdo to udělal?", isPresented: Binding(
            get: { store.askingWhoDid != nil },
            set: { if !$0 { store.askingWhoDid = nil } }
        ), titleVisibility: .visible, presenting: store.askingWhoDid) { occ in
            ForEach(whoDidItOrder(occ)) { member in
                Button("\(member.avatarEmoji) \(member.displayName)\(member.id == store.me.id ? " (já)" : "")") {
                    store.complete(occ, by: member.id)
                }
            }
            Button("Zrušit", role: .cancel) { store.askingWhoDid = nil }
        } message: { occ in
            Text(store.title(of: occ))
        }
        .sheet(item: $quickAdd) { request in
            NewItemView(initial: tab == .home ? .home : .reminder, date: request.date)
        }
    }

    /// Me first, then whoever has the task assigned, then the rest.
    private func whoDidItOrder(_ occ: TaskOccurrence) -> [HouseholdMember] {
        let assigned = Set(store.assigneeIDs(for: occ))
        return store.activeMembers.sorted { a, b in
            if a.id == store.me.id { return true }
            if b.id == store.me.id { return false }
            return assigned.contains(a.id) && !assigned.contains(b.id)
        }
    }
}

/// Opens the form for a new reminder, chore or habit.
struct AddItemAction {
    /// The day the new thing is for (nil = today).
    var open: (LocalDate?) -> Void = { _ in }
}

private struct NewItemRequest: Identifiable {
    let id = UUID()
    let date: LocalDate?
}

extension EnvironmentValues {
    @Entry var addItem = AddItemAction()
}

/// The peach + among the buttons at the top of Dnes and Domov. It used to float over the page,
/// where it covered whatever was under it (her wish).
struct AddItemButton: View {
    @Environment(\.addItem) private var addItem
    /// On Dnes the day picked in the calendar.
    var date: LocalDate? = nil

    var body: some View {
        Button { addItem.open(date) } label: {
            Image(systemName: "plus")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 30, height: 30)
                .background(Theme.peach, in: Circle())
        }
        .accessibilityLabel("Přidat")
    }
}

/// Watches every tap in the window without taking it away from buttons and links underneath,
/// and lets the background bubbles pop.
private struct BubbleTapCatcher: UIViewRepresentable {
    func makeUIView(context: Context) -> CatcherView { CatcherView() }
    func updateUIView(_ uiView: CatcherView, context: Context) {}

    final class CatcherView: UIView, UIGestureRecognizerDelegate {
        private weak var installedOn: UIWindow?
        private lazy var recognizer: UITapGestureRecognizer = {
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
            tap.cancelsTouchesInView = false
            tap.delaysTouchesBegan = false
            tap.delaysTouchesEnded = false
            tap.delegate = self
            return tap
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window, window !== installedOn else { return }
            installedOn?.removeGestureRecognizer(recognizer)
            window.addGestureRecognizer(recognizer)
            installedOn = window
        }

        @objc private func tapped(_ tap: UITapGestureRecognizer) {
            guard tap.state == .ended, let window = tap.view else { return }
            BubbleField.shared.tap(at: tap.location(in: window), reduceMotion: UIAccessibility.isReduceMotionEnabled)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}
