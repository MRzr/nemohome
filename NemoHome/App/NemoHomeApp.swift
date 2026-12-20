import SwiftUI
import NemoCore

@main
struct NemoHomeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance: Appearance = .system

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, CzechFormat.locale)
                .tint(Theme.brand)
                .fontDesign(.rounded)
                .preferredColorScheme(appearance.colorScheme)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshDay() }
        }
    }
}

enum AppTab: Hashable {
    case today, habits, home, shopping, goals, statistics
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var tab: AppTab = .today
    @State private var quickAdd = false
    private var showsAddButton: Bool { tab != .statistics && tab != .shopping && tab != .goals }
    @AppStorage("shoppingBadge") private var shoppingBadge = true
    @AppStorage(AppFeature.shopping.key) private var shoppingOn = true
    @AppStorage(AppFeature.loyaltyCards.key) private var cardsOn = true
    @AppStorage(AppFeature.goals.key) private var goalsOn = true
    /// iPhone fits 5 tabs; a 6th would hide in "Více", where tabs don't open properly.
    /// Then Statistics moves to a button in the Goals tab.
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    private var statisticsInGoals: Bool {
        // By device, not size class: a large iPhone on its side is "regular" but still has a tab bar.
        UIDevice.current.userInterfaceIdiom == .phone && (shoppingOn || cardsOn) && goalsOn
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Dnes", systemImage: "sun.max.fill", value: AppTab.today) { TodayView(openShopping: { tab = .shopping }) }
            Tab("Návyky", systemImage: "leaf.fill", value: AppTab.habits) { HabitsView() }
            Tab("Domov", systemImage: "house.fill", value: AppTab.home) { HomeView() }
            if shoppingOn {
                Tab("Nákup", systemImage: "cart.fill", value: AppTab.shopping) { ShoppingView() }
                    .badge(shoppingBadge ? store.shopping.filter(\.isOnList).count : 0)
            } else if cardsOn {
                // Cards without the shopping list get a tab of their own.
                Tab("Karty", systemImage: "wallet.pass.fill", value: AppTab.shopping) { LoyaltyCardsTab() }
            }
            if goalsOn {
                Tab("Cíle", systemImage: "target", value: AppTab.goals) { GoalsView(showsStatisticsButton: statisticsInGoals) }
                    .badge(Goals.due(store.visibleGoals, today: store.today).count)
            }
            if !statisticsInGoals {
                Tab("Statistiky", systemImage: "chart.bar.fill", value: AppTab.statistics) { StatisticsView() }
            }
        }
        // iPad: tabs at the top that can turn into a sidebar; iPhone keeps the tab bar.
        .tabViewStyle(.sidebarAdaptable)
        .onChange(of: shoppingOn || cardsOn) { _, any in if !any && tab == .shopping { tab = .today } }
        .onChange(of: goalsOn) { _, on in if !on && tab == .goals { tab = .today } }
        .onChange(of: statisticsInGoals) { _, moved in if moved && tab == .statistics { tab = .goals } }
        // Bubbles in the background pop when tapped (alongside whatever else the tap does).
        .simultaneousGesture(SpatialTapGesture(coordinateSpace: .global).onEnded { tap in
            BubbleField.shared.tap(at: tap.location, reduceMotion: reduceMotion)
        })
        .overlay(alignment: .bottomTrailing) {
            if showsAddButton {
                Button { quickAdd = true } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.semibold))
                        .symbolEffect(.bounce, value: quickAdd)
                        .foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .background(LinearGradient(colors: [Theme.brand, Color(hex: "#FF8FA3")],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                        .shadow(color: Theme.brand.opacity(0.35), radius: 10, y: 4)
                }
                .accessibilityLabel("Přidat")
                .padding(.trailing, 20)
                .padding(.bottom, 64)
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                // Right at the bottom, just above the tab bar (iPad: tabs are on top), clear of the + button.
                ToastView(toast: toast) { store.undo() }
                    .padding(.trailing, showsAddButton && !isPad ? 78 : 0)
                    .padding(.bottom, isPad ? 20 : 56)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: toast.id) {
                        try? await Task.sleep(for: .seconds(4))
                        if store.toast?.id == toast.id {
                            withAnimation { store.toast = nil }
                        }
                    }
            }
        }
        .animation(.spring(duration: 0.3), value: store.toast)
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
        .sheet(isPresented: $quickAdd) {
            NewItemView(initial: tab == .habits ? .habit : tab == .home ? .home : .reminder)
        }
    }

    /// Me first, then whoever has the task assigned, then the rest.
    private func whoDidItOrder(_ occ: TaskOccurrence) -> [HouseholdMember] {
        let assigned = Set(store.task(for: occ)?.assigneeIDs ?? [])
        return store.activeMembers.sorted { a, b in
            if a.id == store.me.id { return true }
            if b.id == store.me.id { return false }
            return assigned.contains(a.id) && !assigned.contains(b.id)
        }
    }
}
