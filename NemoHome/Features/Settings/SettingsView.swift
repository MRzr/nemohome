import SwiftUI
import CoreTransferable
import UniformTypeIdentifiers
import NemoCore

enum Appearance: String, CaseIterable, Identifiable {
    /// Dark at night, light the rest of the day, like the scenes.
    case byTime = "Podle denní doby"
    case system = "Podle systému"
    case light = "Světlý"
    case dark = "Tmavý"
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .byTime: return Look.shared.time == .noc ? .dark : .light
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance: Appearance = .byTime
    @AppStorage("shoppingBadge") private var shoppingBadge = true
    @State private var importingBackup = false
    @State private var pendingBackup: NemoBackup?
    @State private var backupError: String?

    private var pendingBackupTitle: String {
        guard let b = pendingBackup else { return "" }
        let date = b.createdAt.formatted(date: .abbreviated, time: .shortened)
        return "Obnovit zálohu z \(date)? \(Czech.count(b.state.planner.habits.count, "návyk", "návyky", "návyků")), "
            + Czech.count(b.state.planner.activeTasks.count, "úkol", "úkoly", "úkolů") + "."
    }
    @State private var confirmDeleteHome = false
    /// Inside the "Další" tab: no own navigation and no "Hotovo".
    var embedded = false

    var body: some View {
        Group {
            NemoForm {
                Section {
                    NavigationLink { ProfileEditView(member: store.me) } label: {
                        HStack(spacing: 12) {
                            MemberAvatar(member: store.me, size: 44)
                            VStack(alignment: .leading) {
                                Text(store.me.displayName).font(.headline)
                                Text("Profil").font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }

                NemoSection("Domácnost") {
                    NavigationLink { HouseholdSettingsView() } label: {
                        LabeledContent("Domácnost a členové") { Text(store.household.name).foregroundStyle(Theme.muted) }
                    }
                    NavigationLink { CategoriesView() } label: { Label("Kategorie připomínek", systemImage: "tag") }
                }

                NemoSection("Upozornění") {
                    NavigationLink { NotificationSettingsView() } label: {
                        LabeledContent {
                            Text(store.notificationSettings.morningSummaryEnabled
                                 ? "Ranní souhrn \(store.notificationSettings.morningSummaryTime.formatted)" : "Vypnuto").foregroundStyle(Theme.muted)
                        } label: {
                            Label("Notifikace", systemImage: "bell")
                        }
                    }
                }

                NemoSection("Funkce") {
                    NavigationLink { FeaturesSettingsView() } label: {
                        Label("Zapnout a vypnout funkce", systemImage: "switch.2")
                    }
                }

                VacationSection()

                NemoSection("Data") {
                    NavigationLink { TrashView() } label: {
                        LabeledContent {
                            Text("\(store.planner.deletedTasks.count)").foregroundStyle(Theme.muted)
                        } label: {
                            Label("Koš", systemImage: "trash")
                        }
                    }
                    LabeledContent {
                        Text(store.isCloudEnabled ? (store.isInJoinedHousehold ? "Zapnuto, sdílená domácnost" : "Zapnuto") : "Jen v tomto zařízení").foregroundStyle(Theme.muted)
                    } label: {
                        Label("iCloud synchronizace", systemImage: "icloud")
                    }
                    LabeledContent {
                        Text(store.storageDescription).foregroundStyle(Theme.muted)
                    } label: {
                        Label("Úložiště", systemImage: "externaldrive")
                    }
                    LabeledContent {
                        Text(NemoStorage.isSharedContainerAvailable ? "Propojeno" : "Chybí App Group")
                            .foregroundStyle(NemoStorage.isSharedContainerAvailable ? Theme.done.readable : Theme.overdue.readable)
                    } label: {
                        Label("Data pro widgety", systemImage: "square.grid.2x2")
                    }
                    ShareLink(item: BackupFile(store: store),
                              preview: SharePreview(NemoBackup.fileName(on: store.today), image: Image(systemName: "doc"))) {
                        Label("Uložit zálohu do souboru", systemImage: "square.and.arrow.up")
                    }
                    Button { importingBackup = true } label: {
                        Label("Obnovit ze zálohy…", systemImage: "square.and.arrow.down")
                    }
                    NavigationLink {
                        DailyBackupsView()
                    } label: {
                        Label("Automatické zálohy", systemImage: "clock.arrow.circlepath")
                    }
                    Button(role: .destructive) { confirmDeleteHome = true } label: {
                        Label("Smazat všechny úkoly domácnosti", systemImage: "house.slash")
                    }
                }

                NemoSection("Vzhled") {
                    NavigationLink { SceneSettingsView() } label: {
                        LabeledContent {
                            Text(Look.shared.environment.title).foregroundStyle(Theme.muted)
                        } label: {
                            Label("Prostředí", systemImage: "photo")
                        }
                    }
                    Picker("Režim", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Toggle(isOn: $shoppingBadge) {
                        Label("Počet položek u karty Nákup", systemImage: "app.badge")
                    }
                }

                Section {
                    LabeledContent("Verze") { Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–").foregroundStyle(Theme.muted) }
                } footer: {
                    Text(store.isCloudEnabled
                         ? "Data se zálohují a synchronizují přes tvůj iCloud. Domácnost můžeš sdílet v Nastavení › Domácnost."
                         : "iCloud není pro aplikaci zapnutý, data jsou jen v tomto iPhonu.").foregroundStyle(Theme.muted)
                }
            }
            .navigationTitle("Nastavení")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { if !embedded { Button("Hotovo") { dismiss() } } } }
            .confirmationDialog("Přesunout všechny úkoly domácnosti do Koše? Půjdou obnovit 30 dní.",
                                isPresented: $confirmDeleteHome, titleVisibility: .visible) {
                Button("Přesunout do Koše", role: .destructive) { store.deleteAllHomeTasks() }
            }
            .fileImporter(isPresented: $importingBackup, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    pendingBackup = try NemoBackup.decode(Data(contentsOf: url))
                } catch {
                    backupError = error.localizedDescription
                }
            }
            .confirmationDialog(pendingBackupTitle,
                                isPresented: Binding(get: { pendingBackup != nil }, set: { if !$0 { pendingBackup = nil } }),
                                titleVisibility: .visible) {
                Button("Nahradit data zálohou", role: .destructive) {
                    if let pendingBackup { store.restore(from: pendingBackup) }
                    pendingBackup = nil
                }
            } message: {
                Text("Všechno, co je teď v aplikaci, se nahradí obsahem zálohy.")
            }
            .alert("Zálohu nejde načíst", isPresented: Binding(get: { backupError != nil }, set: { if !$0 { backupError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(backupError ?? "")
            }
        }
        .inNavigationStack(!embedded)
    }
}

struct ProfileEditView: View {
    @Environment(AppStore.self) private var store
    @State var member: HouseholdMember
    static let emojis = ["🐠", "🐳", "🐙", "🦀", "🐢", "🐬", "🦋", "🌻", "🦊", "🐻", "🐼", "🐝"]

    var body: some View {
        NemoForm {
            TextField("Jméno", text: $member.displayName, prompt: Theme.hint("Jméno"))
            Section {
                LabeledContent("Oslovení") {
                    TextField(CzechName.vocative(member.displayName, gender: member.gender),
                              text: Binding(get: { member.salutation ?? "" },
                                            set: { member.salutation = $0.isEmpty ? nil : $0 }), prompt: Theme.hint(CzechName.vocative(member.displayName, gender: member.gender)))
                        .multilineTextAlignment(.trailing)
                }
                Picker("Rod", selection: $member.gender) {
                    Text("Ona").tag(CzechGender.female)
                    Text("On").tag(CzechGender.male)
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Jak tě oslovovat").foregroundStyle(Theme.muted)
            } footer: {
                Text("„Dobré ráno, \(member.addressed)“ a „\(member.displayName) \(member.past("splnil")) úkol“. Když oslovení nevyplníš, NEMO si ho odvodí ze jména.").foregroundStyle(Theme.muted)
            }
            NemoSection("Avatar") {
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
            NemoSection("Barva") {
                ColorPickerRow(selection: $member.colorHex)
            }
        }
        .navigationTitle(store.isMe(member) ? "Můj profil" : member.displayName)
        .onDisappear { store.updateMember(member) }
    }
}

struct HouseholdSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var name = ""

    var body: some View {
        NemoForm {
            NemoSection("Název") {
                TextField("Název domácnosti", text: $name, prompt: Theme.hint("Název domácnosti"))
                    .onSubmit { store.renameHousehold(name) }
            }
            Section {
                ForEach(store.activeMembers) { m in
                    NavigationLink { ProfileEditView(member: m) } label: {
                        HStack {
                            MemberAvatar(member: m, size: 30)
                            Text(m.displayName + (store.isMe(m) ? " (já)" : ""))
                            Spacer()
                            Text(m.role == .owner ? "Správce" : "Člen").foregroundStyle(Theme.muted)
                        }
                    }
                }
            } header: {
                Text("Členové").foregroundStyle(Theme.muted)
            } footer: {
                Text("Člen je jméno v aplikaci (komu úkol patří). Kdo má k domácnosti přístup, řídí pozvánka níže.").foregroundStyle(Theme.muted)
            }
            HouseholdSharingSection()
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
        NemoList {
            ForEach([NemoCore.Category.Scope.task], id: \.self) { scope in
                Section {
                    let items = store.categories.filter { $0.scope == scope }
                    if items.isEmpty { EmptyHint(text: "Zatím žádné kategorie") }
                    ForEach(items) { c in
                        NavigationLink { CategoryEditView(categoryID: c.id) } label: {
                            HStack {
                                Circle().fill(Color(hex: c.colorHex)).frame(width: 12, height: 12)
                                Text(c.name)
                            }
                        }
                    }
                    .onDelete { offsets in
                        for i in offsets { store.deleteCategory(items[i]) }
                    }
                    .onMove { store.moveCategories(scope: scope, from: $0, to: $1) }
                } header: {
                    Text("Připomínky (osobní úkoly)").foregroundStyle(Theme.muted)
                }
            }
            Section {
                TextField("Název", text: $newName, prompt: Theme.hint("Název"))
                ColorPickerRow(selection: $newColor)
                Button("Přidat") {
                    store.addCategory(.init(name: newName.trimmingCharacters(in: .whitespaces), colorHex: newColor,
                                            symbolName: "tag", scope: newScope))
                    newName = ""
                }
                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            } header: {
                Text("Nová kategorie").foregroundStyle(Theme.muted)
            } footer: {
                Text("Klepnutím kategorii přejmenuješ nebo změníš barvu. Pořadí změníš přes Upravit, smažeš přejetím doleva – úkoly v ní zůstanou, jen bez kategorie.").foregroundStyle(Theme.muted)
            }
        }
        .navigationTitle("Kategorie")
        .toolbar { EditButton() }
    }
}

struct CategoryEditView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let categoryID: UUID
    @State private var name = ""
    @State private var colorHex = "#3B82F6"
    @State private var loaded = false

    var body: some View {
        NemoForm {
            NemoSection("Název") { TextField("Název", text: $name, prompt: Theme.hint("Název")) }
            NemoSection("Barva") { ColorPickerRow(selection: $colorHex) }
        }
        .navigationTitle("Upravit kategorii")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Uložit") {
                    guard var c = store.category(categoryID) else { return dismiss() }
                    c.name = name.trimmingCharacters(in: .whitespaces)
                    c.colorHex = colorHex
                    store.updateCategory(c)
                    dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear {
            guard !loaded, let c = store.category(categoryID) else { return }
            loaded = true
            name = c.name
            colorHex = c.colorHex
        }
    }
}

struct NotificationSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var settings = NotificationSettings()
    @State private var summaryTime = Date()
    @State private var eveningTime = Date()
    @State private var quietStart = Date()
    @State private var quietEnd = Date()
    @State private var loaded = false

    var body: some View {
        NemoForm {
            Section {
                Toggle("Ranní souhrn", isOn: $settings.morningSummaryEnabled)
                if settings.morningSummaryEnabled {
                    DatePicker("Čas", selection: $summaryTime, displayedComponents: .hourAndMinute)
                }
            }
            if settings.morningSummaryEnabled {
                Section {
                    Toggle(isOn: $settings.morning.habits) { Label("Návyky", systemImage: "leaf.fill") }
                    Toggle(isOn: $settings.morning.home) { Label("Domácnost", systemImage: "house.fill") }
                    Toggle(isOn: $settings.morning.reminders) { Label("Připomínky", systemImage: "checklist") }
                    Toggle(isOn: $settings.morning.shopping) { Label("Nákupní seznam", systemImage: "cart.fill") }
                    Picker("Jak vypsat", selection: $settings.morning.style) {
                        ForEach(MorningContent.Style.allCases, id: \.self) { Text($0.czech).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Co v ranním souhrnu").foregroundStyle(Theme.muted)
                } footer: {
                    Text(morningPreview).foregroundStyle(Theme.muted)
                }
            }
            NemoSection("Typy upozornění") {
                Toggle("Připomínky s časem", isOn: $settings.taskReminders)
                Toggle("Večerní návyky", isOn: $settings.habitReminders)
                if settings.habitReminders {
                    DatePicker("Večerní návyky v", selection: $eveningTime, displayedComponents: .hourAndMinute)
                }
                Toggle("Přiřazení úkolu", isOn: $settings.assignments)
                Toggle("Když někdo splní úkol domácnosti", isOn: $settings.sharedChanges)
                Toggle("Když někdo přidá něco do nákupu", isOn: $settings.shoppingAdds)
            }
            Section {
                DatePicker("Tichý režim od", selection: $quietStart, displayedComponents: .hourAndMinute)
                DatePicker("do", selection: $quietEnd, displayedComponents: .hourAndMinute)
                Stepper("Nejvýš \(settings.maxPerDay) upozornění denně", value: $settings.maxPerDay, in: 3...30)
            } header: {
                Text("Ochrana před zahlcením").foregroundStyle(Theme.muted)
            } footer: {
                Text("Připomínka, které nastavíš hodinu, přijde vždycky, i v tichém režimu. Ranní souhrn a večerní návyky se plánují na týden dopředu. Zprávy z domácnosti chodí, když se změny stáhnou z iCloudu.").foregroundStyle(Theme.muted)
            }
        }
        .navigationTitle("Notifikace")
        .onAppear {
            guard !loaded else { return }
            loaded = true
            settings = store.notificationSettings
            summaryTime = store.today.at(hour: settings.morningSummaryTime.hour, minute: settings.morningSummaryTime.minute)
            eveningTime = store.today.at(hour: settings.eveningHabitTime.hour, minute: settings.eveningHabitTime.minute)
            quietStart = store.today.at(hour: settings.quietHoursStart.hour, minute: settings.quietHoursStart.minute)
            quietEnd = store.today.at(hour: settings.quietHoursEnd.hour, minute: settings.quietHoursEnd.minute)
        }
        .onDisappear {
            settings.morningSummaryTime = time(summaryTime)
            settings.eveningHabitTime = time(eveningTime)
            settings.quietHoursStart = time(quietStart)
            settings.quietHoursEnd = time(quietEnd)
            store.updateNotificationSettings(settings)
        }
    }

    private var morningPreview: String {
        if settings.morning.isEmpty { return "Nic nevybráno, ranní souhrn nepřijde." }
        let message = MorningMessage.build(planner: store.planner, today: store.today, memberID: store.me.id,
                                           shopping: store.shopping, content: settings.morning)
        return "Ukázka na dnešek:\n" + (message?.body ?? "Dnes by nic nepřišlo, není co hlásit.")
    }

    private func time(_ date: Date) -> TimeOfDay {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(c.hour ?? 0, c.minute ?? 0)
    }
}

/// The backup as a file for the share sheet (Soubory, AirDrop, Mail…).
struct BackupFile: Transferable {
    let store: AppStore

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let data = try await MainActor.run { try file.store.backupData() }
            let name = await MainActor.run { NemoBackup.fileName(on: file.store.today) }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            try data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

/// Settings › Dovolená: pause habits and move household chores for a few days.
struct VacationSection: View {
    @Environment(AppStore.self) private var store
    @State private var start = Date()
    @State private var end = Calendar.current.date(byAdding: .day, value: 6, to: Date()) ?? Date()
    /// Whose chores wait until you're back.
    private enum Chores: String, CaseIterable, Identifiable {
        case all = "Všechny", mine = "Jen moje", none = "Žádné"
        var id: String { rawValue }
    }
    @State private var chores: Chores = .all
    @State private var confirmEnd = false

    var body: some View {
        Section {
            if let v = store.vacation {
                LabeledContent {
                    Text(v.start > store.today
                         ? "\(CzechFormat.shortDate(v.start)) – \(CzechFormat.shortDate(v.end))"
                         : "do \(CzechFormat.shortDate(v.end))").foregroundStyle(Theme.muted)
                } label: {
                    Label(v.start > store.today ? "Dovolená naplánovaná" : "Jsi na dovolené", systemImage: "beach.umbrella")
                }
                Button(v.start > store.today ? "Zrušit dovolenou" : "Ukončit dovolenou dřív", role: .destructive) {
                    confirmEnd = true
                }
            } else {
                LabeledContent("Od") {
                    // Its full width, or the year gets cut off ("08.01.20…").
                    DatePicker("Od", selection: $start, in: Date()..., displayedComponents: .date).labelsHidden().fixedSize()
                }
                LabeledContent("Do") {
                    // Its full width, or the year gets cut off ("08.01.20…").
                    DatePicker("Do", selection: $end, in: start..., displayedComponents: .date).labelsHidden().fixedSize()
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Posunout domácí úkoly")
                    Picker("Posunout domácí úkoly", selection: $chores) {
                        ForEach(Chores.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)
                Button {
                    store.startVacation(from: LocalDate(date: start), to: LocalDate(date: max(start, end)),
                                        movesHomeTasks: chores != .none, onlyMine: chores == .mine)
                } label: {
                    Label("Začít dovolenou", systemImage: "beach.umbrella")
                }
            }
        } header: {
            Text("Režim dovolená").foregroundStyle(Theme.muted)
        } footer: {
            Text("Návyky se na dny dovolené pozastaví: série nespadne a do statistik se ty dny nepočítají. Domácí úkoly z té doby počkají na den po návratu a neberou se jako odložené. Když jedeš jen ty, vyber „Jen moje“: posunou se úkoly, které máš na starosti jen ty, a ostatní zůstanou doma, jak jsou. Kde se střídáte, tě zatím zastoupí další v pořadí. Na dovolené chodí jen připomínky s nastavenou hodinou.").foregroundStyle(Theme.muted)
        }
        .confirmationDialog("Ukončit dovolenou? Návyky se od dneška zase počítají. Přesunuté úkoly zůstanou, kde jsou.",
                            isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Ukončit", role: .destructive) { store.endVacation() }
        }
        .onChange(of: start) { _, new in if end < new { end = new } }
    }
}
