import SwiftUI
import NemoCore

enum Appearance: String, CaseIterable, Identifiable {
    case system = "Podle systému"
    case light = "Světlý"
    case dark = "Tmavý"
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance: Appearance = .system
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink { ProfileEditView(member: store.me) } label: {
                        HStack(spacing: 12) {
                            MemberAvatar(member: store.me, size: 44)
                            VStack(alignment: .leading) {
                                Text(store.me.displayName).font(.headline)
                                Text("Profil").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Domácnost") {
                    NavigationLink { HouseholdSettingsView() } label: {
                        LabeledContent("Domácnost a členové", value: store.household.name)
                    }
                    NavigationLink { CategoriesView() } label: { Label("Kategorie", systemImage: "tag") }
                }

                Section("Upozornění") {
                    NavigationLink { NotificationSettingsView() } label: {
                        LabeledContent {
                            Text(store.notificationSettings.morningSummaryEnabled
                                 ? "Ranní souhrn \(store.notificationSettings.morningSummaryTime.formatted)" : "Vypnuto")
                        } label: {
                            Label("Notifikace", systemImage: "bell")
                        }
                    }
                }

                Section("Data") {
                    NavigationLink { TrashView() } label: {
                        LabeledContent {
                            Text("\(store.planner.deletedTasks.count)")
                        } label: {
                            Label("Koš", systemImage: "trash")
                        }
                    }
                    LabeledContent {
                        Text("Jen v tomto zařízení")
                    } label: {
                        Label("iCloud synchronizace", systemImage: "icloud")
                    }
                    Button(role: .destructive) { confirmReset = true } label: {
                        Label("Obnovit ukázková data", systemImage: "arrow.counterclockwise")
                    }
                }

                Section("Vzhled") {
                    Picker("Režim", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.rawValue).tag($0) }
                    }
                }

                Section {
                    LabeledContent("Verze", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
                } footer: {
                    Text("Synchronizace a sdílení přes iCloud přibudou ve Fázi 4. Do té doby se data ukládají jen v tomto iPhonu.")
                }
            }
            .navigationTitle("Nastavení")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } } }
            .confirmationDialog("Nahradit všechna data ukázkovými? Tvoje změny se ztratí.", isPresented: $confirmReset,
                                titleVisibility: .visible) {
                Button("Nahradit", role: .destructive) { store.resetToSampleData() }
            }
        }
    }
}

struct ProfileEditView: View {
    @Environment(AppStore.self) private var store
    @State var member: HouseholdMember
    static let emojis = ["🐠", "🐳", "🐙", "🦀", "🐢", "🐬", "🦋", "🌻", "🦊", "🐻", "🐼", "🐝"]

    var body: some View {
        Form {
            TextField("Jméno", text: $member.displayName)
            Section("Avatar") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                    ForEach(Self.emojis, id: \.self) { e in
                        Text(e).font(.title)
                            .frame(width: 44, height: 44)
                            .background(member.avatarEmoji == e ? Color(hex: member.colorHex).opacity(0.25) : .clear, in: Circle())
                            .onTapGesture { member.avatarEmoji = e }
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }
            Section("Barva") {
                HStack {
                    ForEach(HabitFormView.colors, id: \.self) { c in
                        Circle().fill(Color(hex: c)).frame(width: 26, height: 26)
                            .overlay(Circle().stroke(.primary, lineWidth: member.colorHex == c ? 2 : 0))
                            .onTapGesture { member.colorHex = c }
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }
        }
        .navigationTitle(member.isCurrentUser ? "Můj profil" : member.displayName)
        .onDisappear { store.updateMember(member) }
    }
}

struct HouseholdSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var name = ""

    var body: some View {
        Form {
            Section("Název") {
                TextField("Název domácnosti", text: $name)
                    .onSubmit { store.renameHousehold(name) }
            }
            Section {
                ForEach(store.members) { m in
                    NavigationLink { ProfileEditView(member: m) } label: {
                        HStack {
                            MemberAvatar(member: m, size: 30)
                            Text(m.displayName)
                            Spacer()
                            Text(m.role == .owner ? "Správce" : "Člen").foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Členové")
            } footer: {
                Text("Pozvánky přes iCloud, odebrání člena a synchronizace mezi telefony přibudou ve Fázi 4. Teď jde o ukázkové členy.")
            }
        }
        .navigationTitle("Domácnost")
        .onAppear { name = store.household.name }
        .onDisappear { if name != store.household.name && !name.isEmpty { store.renameHousehold(name) } }
    }
}

struct CategoriesView: View {
    @Environment(AppStore.self) private var store
    @State private var newName = ""
    @State private var newScope: NemoCore.Category.Scope = .task
    @State private var newColor = "#3B82F6"

    var body: some View {
        Form {
            ForEach([NemoCore.Category.Scope.habit, .task], id: \.self) { scope in
                Section(scope == .habit ? "Návyky" : "Úkoly") {
                    ForEach(store.categories.filter { $0.scope == scope }) { c in
                        HStack {
                            Circle().fill(Color(hex: c.colorHex)).frame(width: 12, height: 12)
                            Text(c.name)
                        }
                    }
                    .onDelete { offsets in
                        let items = store.categories.filter { $0.scope == scope }
                        for i in offsets { store.deleteCategory(items[i]) }
                    }
                }
            }
            Section("Nová kategorie") {
                TextField("Název", text: $newName)
                Picker("Pro", selection: $newScope) {
                    Text("Úkoly").tag(NemoCore.Category.Scope.task)
                    Text("Návyky").tag(NemoCore.Category.Scope.habit)
                }
                HStack {
                    ForEach(HabitFormView.colors, id: \.self) { c in
                        Circle().fill(Color(hex: c)).frame(width: 24, height: 24)
                            .overlay(Circle().stroke(.primary, lineWidth: newColor == c ? 2 : 0))
                            .onTapGesture { newColor = c }
                            .accessibilityAddTraits(.isButton)
                    }
                }
                Button("Přidat") {
                    store.addCategory(.init(name: newName, colorHex: newColor, symbolName: "tag", scope: newScope))
                    newName = ""
                }
                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Kategorie")
    }
}

struct NotificationSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var settings = NotificationSettings()
    @State private var summaryTime = Date()
    @State private var quietStart = Date()
    @State private var quietEnd = Date()
    @State private var loaded = false

    var body: some View {
        Form {
            Section {
                Toggle("Ranní souhrn", isOn: $settings.morningSummaryEnabled)
                if settings.morningSummaryEnabled {
                    DatePicker("Čas", selection: $summaryTime, displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text("Ukázka: " + store.summary.morningMessage.body)
            }
            Section("Typy upozornění") {
                Toggle("Připomínky úkolů", isOn: $settings.taskReminders)
                Toggle("Blížící se termín", isOn: $settings.upcomingDeadlines)
                Toggle("Úkoly po termínu", isOn: $settings.overdue)
                Toggle("Návyky", isOn: $settings.habitReminders)
                Toggle("Přiřazení úkolu", isOn: $settings.assignments)
                Toggle("Změny ve sdílených úkolech", isOn: $settings.sharedChanges)
            }
            Section {
                DatePicker("Tichý režim od", selection: $quietStart, displayedComponents: .hourAndMinute)
                DatePicker("do", selection: $quietEnd, displayedComponents: .hourAndMinute)
                Stepper("Nejvýš \(settings.maxPerDay) upozornění denně", value: $settings.maxPerDay, in: 3...30)
            } header: {
                Text("Ochrana před zahlcením")
            } footer: {
                Text("Nastavení se ukládá už teď. Samotné posílání notifikací přibude ve Fázi 5.")
            }
        }
        .navigationTitle("Notifikace")
        .onAppear {
            guard !loaded else { return }
            loaded = true
            settings = store.notificationSettings
            summaryTime = store.today.at(hour: settings.morningSummaryTime.hour, minute: settings.morningSummaryTime.minute)
            quietStart = store.today.at(hour: settings.quietHoursStart.hour, minute: settings.quietHoursStart.minute)
            quietEnd = store.today.at(hour: settings.quietHoursEnd.hour, minute: settings.quietHoursEnd.minute)
        }
        .onDisappear {
            settings.morningSummaryTime = time(summaryTime)
            settings.quietHoursStart = time(quietStart)
            settings.quietHoursEnd = time(quietEnd)
            store.updateNotificationSettings(settings)
        }
    }

    private func time(_ date: Date) -> TimeOfDay {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(c.hour ?? 0, c.minute ?? 0)
    }
}
