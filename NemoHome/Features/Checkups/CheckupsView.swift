import SwiftUI
import UIKit
import NemoCore

/// A person check-ups are kept for: a household member or an extra person (Viki).
struct CheckupPersonRef: Identifiable, Hashable {
    let id: UUID
    let name: String
    let emoji: String
    let colorHex: String
    let isMember: Bool
    let isMe: Bool

    /// "Já" for the person using this iPhone.
    var displayName: String { isMe ? "Já" : name }
}

private extension Checkup.Status {
    var color: Color {
        switch self {
        case .ok: Theme.done
        case .soon: Theme.postponed
        case .overdue: Theme.overdue
        }
    }
}

// MARK: - Overview

/// "Preventivní prohlídky" (in Další): every check-up of the family with its next date and a
/// green / orange / red state, a filter by person and each person's important health details.
/// A month before each next date a reminder "Viki – objednat dentální hygienu" goes to Připomínky.
struct CheckupsView: View {
    @Environment(AppStore.self) private var store
    @State private var filter: UUID?
    @State private var editing: Checkup?
    @State private var markingDone: Checkup?
    @State private var deleting: Checkup?
    @State private var editingPerson: CheckupPerson?
    @State private var editingHealth: HealthInfo?

    var body: some View {
        let people = store.checkupPeople
        let all = Checkups.sorted(store.checkups)
        let shown = all.filter { filter == nil || $0.personID == filter }
        let person = filter.flatMap { id in people.first { $0.id == id } }
        List {
            Section {
                PersonFilterBar(people: people, selection: $filter) {
                    editingPerson = CheckupPerson(name: "")
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                .listRowBackground(Color.clear)
            }

            if let person {
                Section {
                    HealthInfoCard(info: store.healthInfo(for: person.id)) {
                        editingHealth = store.healthInfo(for: person.id)
                    }
                } header: {
                    HStack {
                        Text("Důležité údaje")
                        Spacer()
                        if !person.isMember, let stored = store.checkupPersons.first(where: { $0.id == person.id }) {
                            Button("Upravit osobu") { editingPerson = stored }
                                .font(.caption.weight(.semibold))
                                .textCase(nil)
                        }
                    }
                } footer: {
                    Label("Jen pro tebe. S domácností se nesdílí.", systemImage: "lock.fill")
                }
            }

            if !shown.isEmpty {
                Section {
                    StatusSummary(checkups: shown, today: store.today)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }

            Section {
                if shown.isEmpty {
                    VStack(spacing: 6) {
                        Text("🩺").font(.system(size: 44))
                        Text(person == nil ? "Zatím žádné prohlídky" : "\(person!.displayName) zatím nemá prohlídky")
                            .font(.headline)
                        Text("Přidej prohlídku a NEMO měsíc před termínem připomene, ať se objednáte.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button {
                            editing = newCheckup()
                        } label: {
                            Label("Přidat prohlídku", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.brand)
                        .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .listRowBackground(Color.clear)
                }
                ForEach(shown) { checkup in
                    Button { editing = checkup } label: {
                        CheckupRow(checkup: checkup, person: store.checkupPerson(checkup.personID),
                                   showsPerson: filter == nil)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .leading) {
                        Button { markingDone = checkup } label: {
                            Label("Absolvováno", systemImage: "checkmark")
                        }
                        .tint(Theme.done)
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { deleting = checkup } label: {
                            Label("Smazat", systemImage: "trash")
                        }
                    }
                    .contextMenu {
                        Button { markingDone = checkup } label: { Label("Absolvováno…", systemImage: "checkmark.circle") }
                        Button { editing = checkup } label: { Label("Upravit", systemImage: "pencil") }
                        Button(role: .destructive) { deleting = checkup } label: { Label("Smazat", systemImage: "trash") }
                    }
                }
            }
        }
        .nemoListStyle()
        .navigationTitle("Preventivní prohlídky")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = newCheckup() } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Přidat prohlídku")
            }
        }
        .sheet(item: $editing) { CheckupForm(checkup: $0) }
        .sheet(item: $markingDone) { CheckupDoneSheet(checkup: $0) }
        .sheet(item: $editingPerson) { person in
            CheckupPersonForm(person: person) { deleted in if deleted { filter = nil } }
        }
        .sheet(item: $editingHealth) { info in
            HealthInfoForm(info: info, personName: store.checkupPerson(info.id)?.displayName ?? "")
        }
        .confirmationDialog("Smazat prohlídku?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { checkup in
            Button("Smazat", role: .destructive) { store.deleteCheckup(checkup) }
        } message: { _ in
            Text("Smaže se i její automatická připomínka, pokud ještě není splněná.")
        }
        .onChange(of: store.checkupPeople.map(\.id)) { _, ids in
            if let f = filter, !ids.contains(f) { filter = nil }
        }
    }

    private func newCheckup() -> Checkup {
        Checkup(personID: filter ?? store.me.id, title: "", lastDate: store.today)
    }
}

/// "Všichni · Já · Matěj · Viki · +" chips.
private struct PersonFilterBar: View {
    let people: [CheckupPersonRef]
    @Binding var selection: UUID?
    let onAdd: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: "Všichni", emoji: "👨‍👩‍👧", selected: selection == nil) { selection = nil }
                ForEach(people) { person in
                    chip(title: person.displayName, emoji: person.emoji, selected: selection == person.id) {
                        selection = person.id
                    }
                }
                Button(action: onAdd) {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(Theme.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Přidat osobu")
            }
            .padding(.horizontal, 16)
        }
    }

    private func chip(title: String, emoji: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(emoji)
                Text(title).font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(selected ? AnyShapeStyle(Theme.brand.gradient) : AnyShapeStyle(Theme.card), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// "🔴 1 po termínu · 🟠 2 blíží se · 🟢 5 v pořádku"
private struct StatusSummary: View {
    let checkups: [Checkup]
    let today: LocalDate

    var body: some View {
        let counts = Dictionary(grouping: checkups) { $0.status(today: today) }.mapValues(\.count)
        HStack(spacing: 8) {
            ForEach([Checkup.Status.overdue, .soon, .ok], id: \.self) { status in
                let n = counts[status] ?? 0
                VStack(spacing: 2) {
                    Text("\(n)").font(.title3.weight(.bold).monospacedDigit())
                    Text(status.czech).font(.caption2.weight(.medium))
                }
                .foregroundStyle(n == 0 ? Color.secondary : status.color)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background((n == 0 ? Color.secondary : status.color).opacity(0.12),
                            in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
            }
        }
    }
}

struct CheckupRow: View {
    @Environment(AppStore.self) private var store
    let checkup: Checkup
    let person: CheckupPersonRef?
    var showsPerson = true

    var body: some View {
        let today = store.today
        let status = checkup.status(today: today)
        HStack(alignment: .top, spacing: 12) {
            Text(person?.emoji ?? "🩺").font(.title3)
                .frame(width: 40, height: 40)
                .background(Color(hex: person?.colorHex ?? "#F28C38").opacity(0.2), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(checkup.title).font(.headline)
                    Spacer(minLength: 6)
                    Text("\(status.emoji) \(status.czech)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(status.color)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(status.color.opacity(0.14), in: Capsule())
                        .fixedSize()
                }
                let who = [showsPerson ? person?.displayName : nil, checkup.doctor.isEmpty ? nil : checkup.doctor]
                    .compactMap { $0 }.joined(separator: " · ")
                if !who.isEmpty {
                    Text(who).font(.subheadline).foregroundStyle(.secondary)
                }
                Text("Naposledy \(AppStore.czechDate(checkup.lastDate)) · každých \(checkup.intervalText)")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                    Text("Další \(AppStore.czechDate(checkup.nextDate))").fontWeight(.semibold)
                    Text("· " + Self.relative(checkup.nextDate, today: today))
                }
                .font(.caption)
                .foregroundStyle(status == .ok ? Color.primary : status.color)
                if !checkup.note.isEmpty {
                    Text(checkup.note).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    /// "dnes", "za 12 dní", "za 5 měsíců", "14 dní po termínu"
    static func relative(_ day: LocalDate, today: LocalDate) -> String {
        let days = today.days(until: day)
        if days == 0 { return "dnes" }
        if days < 0 {
            let late = -days
            return late < 60 ? Czech.count(late, "den", "dny", "dní") + " po termínu"
                             : Czech.count(late / 30, "měsíc", "měsíce", "měsíců") + " po termínu"
        }
        if days < 60 { return "za " + Czech.count(days, "den", "dny", "dní") }
        return "za " + Czech.count(today.months(until: day), "měsíc", "měsíce", "měsíců")
    }
}

// MARK: - Add / edit

struct CheckupForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var checkup: Checkup
    @State private var lastDate = Date()
    /// nil = own interval.
    @State private var preset: Int? = 12
    @State private var customValue = 18
    @State private var customInYears = false
    @State private var markingDone = false
    @State private var confirmDelete = false

    private var isNew: Bool { !store.checkups.contains { $0.id == checkup.id } }

    private var months: Int {
        if let preset { return preset }
        return max(1, customInYears ? customValue * 12 : customValue)
    }

    private var preview: Checkup {
        var c = checkup
        c.lastDate = LocalDate(date: lastDate)
        c.intervalMonths = months
        return c
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Osoba") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.checkupPeople) { person in
                                let on = checkup.personID == person.id
                                Button { checkup.personID = person.id } label: {
                                    HStack(spacing: 4) {
                                        Text(person.emoji)
                                        Text(person.displayName).font(.subheadline.weight(.semibold))
                                    }
                                    .padding(.horizontal, 11).padding(.vertical, 6)
                                    .foregroundStyle(on ? Color.white : Color.primary)
                                    .background(on ? AnyShapeStyle(Theme.brand.gradient) : AnyShapeStyle(Theme.subtle), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Section {
                    TextField("Název, např. Preventivní prohlídka", text: $checkup.title)
                        .font(.title3)
                    SuggestionChips(items: Checkups.titleSuggestions, selected: checkup.title) { checkup.title = $0 }
                    TextField("Lékař / zařízení, např. Zubař", text: $checkup.doctor)
                    SuggestionChips(items: Checkups.doctorSuggestions, selected: checkup.doctor) { checkup.doctor = $0 }
                } header: {
                    Text("Prohlídka")
                }

                Section("Poslední prohlídka") {
                    DatePicker("Datum", selection: $lastDate, in: ...Date.now.addingTimeInterval(86_400 * 366),
                               displayedComponents: .date)
                        .environment(\.locale, CzechFormat.locale)
                }

                Section {
                    Picker("Interval", selection: $preset) {
                        ForEach(Checkups.presetIntervals, id: \.self) { m in
                            Text(m % 12 == 0 ? "\(m / 12) r" : "\(m) m").tag(Int?.some(m))
                        }
                        Text("Vlastní").tag(Int?.none)
                    }
                    .pickerStyle(.segmented)
                    if preset == nil {
                        HStack {
                            Stepper("Každých \(customValue)", value: $customValue, in: 1...120)
                            Picker("", selection: $customInYears) {
                                Text(Czech.plural(customValue, "měsíc", "měsíce", "měsíců")).tag(false)
                                Text(Czech.plural(customValue, "rok", "roky", "let")).tag(true)
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .fixedSize()
                        }
                    }
                } header: {
                    Text("Opakovat každých")
                } footer: {
                    Text("\(Checkups.intervalText(months).capitalizedFirst) · další termín \(AppStore.czechDate(preview.nextDate)). "
                         + "Připomínka „objednat“ přijde \(AppStore.czechDate(preview.reminderDate)).")
                }

                Section("Poznámka") {
                    TextField("Nepovinné, např. telefon do ordinace", text: $checkup.note, axis: .vertical)
                        .lineLimit(1...4)
                }

                if !isNew {
                    Section {
                        Button { markingDone = true } label: {
                            Label("Označit jako absolvovanou", systemImage: "checkmark.circle.fill")
                        }
                        .tint(Theme.done)
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Smazat prohlídku", systemImage: "trash")
                        }
                    } footer: {
                        if !checkup.history.isEmpty {
                            Text("Dřívější prohlídky: " + checkup.history.reversed().prefix(6).map(AppStore.czechDate).joined(separator: ", "))
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Nová prohlídka" : "Upravit prohlídku")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        store.saveCheckup(preview)
                        dismiss()
                    }
                    .disabled(checkup.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .sheet(isPresented: $markingDone) {
                CheckupDoneSheet(checkup: checkup) { dismiss() }
            }
            .confirmationDialog("Smazat prohlídku?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Smazat", role: .destructive) {
                    store.deleteCheckup(checkup)
                    dismiss()
                }
            } message: {
                Text("Smaže se i její automatická připomínka, pokud ještě není splněná.")
            }
            .onAppear {
                lastDate = checkup.lastDate.at(hour: 12, minute: 0)
                if Checkups.presetIntervals.contains(checkup.intervalMonths) {
                    preset = checkup.intervalMonths
                } else {
                    preset = nil
                    customInYears = checkup.intervalMonths % 12 == 0
                    customValue = customInYears ? checkup.intervalMonths / 12 : checkup.intervalMonths
                }
            }
        }
    }
}

/// Tappable suggestions under a text field; the chosen one is highlighted.
private struct SuggestionChips: View {
    let items: [String]
    let selected: String
    let onPick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items, id: \.self) { item in
                    let on = item.caseInsensitiveCompare(selected.trimmingCharacters(in: .whitespaces)) == .orderedSame
                    Button { onPick(item) } label: {
                        Text(item)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .foregroundStyle(on ? Color.white : Theme.brand)
                            .background(on ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Theme.brand.opacity(0.12)), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// "Absolvováno": the day of the visit (today by default). The next date and reminder move on from it.
struct CheckupDoneSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let checkup: Checkup
    var onDone: () -> Void = {}
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 8) {
                DatePicker("Kdy proběhla", selection: $date, in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .environment(\.locale, CzechFormat.locale)
                let next = LocalDate(date: date).adding(months: checkup.intervalMonths)
                Label("Další termín \(AppStore.czechDate(next))", systemImage: "calendar.badge.clock")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.done)
                    .padding(.horizontal)
            }
            .padding()
            .navigationTitle(checkup.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Absolvováno") {
                        store.markCheckupDone(checkup, on: LocalDate(date: date))
                        dismiss()
                        onDone()
                    }
                }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - People

/// Add, rename or remove an extra person (a child, a grandparent).
struct CheckupPersonForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var person: CheckupPerson
    var onClose: (_ deleted: Bool) -> Void = { _ in }
    @State private var confirmDelete = false

    private static let emojis = ["🧒", "👧", "👦", "👶", "👩", "👨", "👵", "👴", "🐶", "🐱"]
    private static let colors = ["#F28DB2", "#7FB7BE", "#A78BDA", "#F2A65A", "#7BC67E", "#5DA9E9"]
    private var isNew: Bool { !store.checkupPersons.contains { $0.id == person.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Jméno, např. Viki", text: $person.name).font(.title3)
                }
                Section("Ikonka") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 10) {
                        ForEach(Self.emojis, id: \.self) { e in
                            Button { person.emoji = e } label: {
                                Text(e).font(.title2)
                                    .frame(width: 44, height: 44)
                                    .background(person.emoji == e ? Theme.brand.opacity(0.25) : Theme.subtle, in: Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack {
                        ForEach(Self.colors, id: \.self) { hex in
                            Button { person.colorHex = hex } label: {
                                Circle().fill(Color(hex: hex)).frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(Color.primary, lineWidth: person.colorHex == hex ? 2 : 0))
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                if !isNew {
                    Section {
                        Button("Odebrat osobu", role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text("Členové domácnosti jsou tu vždycky; přidávat a odebírat jde jen další osoby, např. děti.")
                    }
                }
            }
            .navigationTitle(isNew ? "Nová osoba" : "Upravit osobu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        store.saveCheckupPerson(person)
                        dismiss()
                        onClose(false)
                    }
                    .disabled(person.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("Odebrat \(person.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Odebrat i s prohlídkami", role: .destructive) {
                    store.deleteCheckupPerson(person)
                    dismiss()
                    onClose(true)
                }
            } message: {
                Text("Smažou se i její prohlídky, otevřené připomínky a důležité údaje.")
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Important health details

/// The person's important details. The birth number stays hidden until tapped.
struct HealthInfoCard: View {
    let info: HealthInfo
    let onEdit: () -> Void
    @State private var revealed = false

    var body: some View {
        let rows = info.filled
        if rows.isEmpty {
            Button(action: onEdit) {
                Label("Přidat krevní skupinu, rodné číslo, pojišťovnu…", systemImage: "plus.circle.fill")
                    .font(.subheadline)
            }
            .tint(Theme.brand)
        } else {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                let secret = row.label == "Rodné číslo" || row.label == "Číslo pojištěnce"
                HStack(alignment: .firstTextBaseline) {
                    Text(row.label).foregroundStyle(.secondary)
                    Spacer(minLength: 12)
                    Text(secret && !revealed ? String(repeating: "•", count: min(10, row.value.count)) : row.value)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                    if secret {
                        Button { revealed.toggle() } label: {
                            Image(systemName: revealed ? "eye.slash" : "eye").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(revealed ? "Skrýt" : "Zobrazit")
                    }
                }
                .font(.subheadline)
                .contextMenu {
                    Button { UIPasteboard.general.string = row.value } label: { Label("Kopírovat", systemImage: "doc.on.doc") }
                }
            }
            Button("Upravit údaje", action: onEdit)
                .font(.subheadline)
                .tint(Theme.brand)
        }
    }
}

struct HealthInfoForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var info: HealthInfo
    let personName: String

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Krevní skupina", selection: $info.bloodType) {
                        Text("Nevím").tag("")
                        ForEach(HealthInfo.bloodTypes, id: \.self) { Text($0).tag($0) }
                        if !info.bloodType.isEmpty && !HealthInfo.bloodTypes.contains(info.bloodType) {
                            Text(info.bloodType).tag(info.bloodType)
                        }
                    }
                    LabeledContent("Rodné číslo") {
                        TextField("000000/0000", text: $info.birthNumber)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Section("Pojištění") {
                    HStack {
                        TextField("Pojišťovna", text: $info.insurance)
                        Menu {
                            ForEach(HealthInfo.insurers, id: \.self) { name in
                                Button(name) { info.insurance = name }
                            }
                        } label: {
                            Image(systemName: "chevron.up.chevron.down")
                        }
                    }
                    TextField("Číslo pojištěnce (pokud se liší)", text: $info.insuranceNumber)
                        .keyboardType(.numbersAndPunctuation)
                }
                Section("Zdraví") {
                    TextField("Alergie", text: $info.allergies, axis: .vertical)
                    TextField("Léky", text: $info.medications, axis: .vertical)
                    TextField("Diagnózy, chronická onemocnění", text: $info.conditions, axis: .vertical)
                    TextField("Kontakt v nouzi", text: $info.emergencyContact)
                }
                Section {
                    ForEach($info.extra) { $field in
                        HStack {
                            TextField("Název", text: $field.label).frame(maxWidth: 130)
                            Divider()
                            TextField("Hodnota", text: $field.value)
                        }
                    }
                    .onDelete { info.extra.remove(atOffsets: $0) }
                    Button {
                        info.extra.append(HealthInfo.Field(label: "", value: ""))
                    } label: {
                        Label("Přidat vlastní údaj", systemImage: "plus")
                    }
                } header: {
                    Text("Další údaje")
                } footer: {
                    Text("Např. očkovací průkaz, brýle, praktický lékař. Tyto údaje zůstávají jen u tebe (v tvém iCloudu) a s domácností se nesdílí.")
                }
            }
            .navigationTitle(personName.isEmpty ? "Důležité údaje" : "Údaje · \(personName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        store.saveHealthInfo(info)
                        dismiss()
                    }
                }
            }
        }
    }
}
