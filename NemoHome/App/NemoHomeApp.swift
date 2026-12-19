import SwiftUI
import NemoCore

@main
struct NemoHomeApp: App {
    @State private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance: Appearance = .system

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, CzechFormat.locale)
                .tint(Theme.brand)
                .preferredColorScheme(appearance.colorScheme)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshDay() }
        }
    }
}

enum AppTab: Hashable {
    case today, habits, home, calendar, statistics
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab: AppTab = .today
    @State private var quickAdd = false

    var body: some View {
        TabView(selection: $tab) {
            Tab("Dnes", systemImage: "sun.max", value: AppTab.today) { TodayView() }
            Tab("Návyky", systemImage: "flame", value: AppTab.habits) { HabitsView() }
            Tab("Domov", systemImage: "house", value: AppTab.home) { HomeView() }
            Tab("Kalendář", systemImage: "calendar", value: AppTab.calendar) { CalendarView() }
            Tab("Statistiky", systemImage: "chart.bar", value: AppTab.statistics) { StatisticsView() }
        }
        .overlay(alignment: .bottomTrailing) {
            if tab != .statistics {
                Button { quickAdd = true } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .background(Theme.brand, in: Circle())
                        .shadow(color: Theme.brand.opacity(0.35), radius: 10, y: 4)
                }
                .accessibilityLabel("Přidat")
                .padding(.trailing, 20)
                .padding(.bottom, 64)
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                ToastView(toast: toast) { store.undo() }
                    .padding(.bottom, 132)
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
        .sheet(isPresented: $quickAdd) {
            QuickAddView(defaultKind: tab == .habits ? .habit : tab == .home ? .home : .reminder)
        }
    }
}
