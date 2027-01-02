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
        NemoList {
            Section {
                PersonFilterBar(people: people, selection: $filter) {
                    editingPerson = CheckupPerson(name: "")
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                .listRowBackground(Color.clear)
            }

            if let person {
                Section {
                    RecipientsPicker(personID: person.id)
                } header: {
                    Text("Připomínky posílat").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Komu z NEMO přijde „\(person.name) – objednat …“ do Připomínek a jako upozornění. Když nikdo není vybraný, dostanou je všichni.").foregroundStyle(Theme.muted)
                }

                Section {
                    HealthInfoCard(info: store.healthInfo(for: person.id)) {
                        editingHealth = store.healthInfo(for: person.id)
                    }
                } header: {
                    HStack {
                        Text("Důležité údaje").foregroundStyle(Theme.muted)
                        Spacer()
                        if !person.isMember, let stored = store.checkupPersons.first(where: { $0.id == person.id }) {
                            Button("Upravit osobu") { editingPerson = stored }
                                .font(.caption.weight(.semibold))
                                .textCase(nil)
                        }
                    }
                } footer: {
                    Label("Jen pro tebe. S domácností se nesdílí.", systemImage: "lock.fill").foregroundStyle(Theme.muted)
                }
            }

            if !shown.isEmpty {
                Section {
                    StatusSummary(checkups: shown, today: store.today)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }

            if shown.isEmpty {
                Section {
                    VStack(spacing: 6) {
                        Text("🩺").font(.system(size: 44))
                        Text(person == nil ? "Zatím žádné prohlídky" : "\(person!.displayName) zatím nemá prohlídky")
                            .font(.headline)
                        Text("Přidej prohlídku a NEMO měsíc před termínem připomene, ať se objednáte.")
                            .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                        Button {
                            editing = newCheckup()
                        } label: {
                            Label("Přidat prohlídku", systemImage: "plus").foregroundStyle(Theme.brand.onFilled)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.brand.filled)
                        .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .listRowBackground(Color.clear)
                }
            }
            // Like her table: one block per person (just one when filtered), soonest first.
            ForEach(people.filter { p in shown.contains { $0.personID == p.id } }) { p in
                Section {
                    ForEach(shown.filter { $0.personID == p.id }) { checkup in
                        row(checkup)
                    }
                } header: {
                    if filter == nil {
                        HStack(spacing: 6) {
                            Text("\(p.emoji) \(p.displayName)").font(.subheadline.weight(.bold))
                            Spacer()
                            Label(recipientsText(p.id), systemImage: "bell.fill")
                                .font(.caption2)
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                        }
                        .textCase(nil)
                    }
                }
            }
            // Check-ups of someone no longer in the list (a removed member).
            let orphans = shown.filter { c in !people.contains { $0.id == c.personID } }
            if !orphans.isEmpty {
                NemoSection("Ostatní") {
                    ForEach(orphans) { row($0) }
                }
            }
        }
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

    /// "Já, Matěj" or "všichni".
    private func recipientsText(_ personID: UUID) -> String {
        let ids = store.checkupRecipientIDs(for: personID)
        guard !ids.isEmpty else { return "všichni" }
        let mine = store.myMemberIDs
        let names = ids.compactMap { id -> String? in
            mine.contains(id) ? "Já" : store.member(id)?.displayName
        }
        return Array(Set(names)).sorted { ($0 == "Já" ? 0 : 1, $0) < ($1 == "Já" ? 0 : 1, $1) }.joined(separator: ", ")
    }

    private func newCheckup() -> Checkup {
        Checkup(personID: filter ?? store.me.id, title: "", lastDate: store.today.startOfMonth)
    }

    private func row(_ checkup: Checkup) -> some View {
        Button { editing = checkup } label: { CheckupRow(checkup: checkup) }
            .buttonStyle(.plain)
            .swipeActions(edge: .leading) {
                Button { markingDone = checkup } label: {
                    Label("Absolvováno", systemImage: "checkmark")
                }
                .tint(Theme.done.underWhite)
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

/// Chips of the household's NEMO users; tap to send this person's reminders to them or not.
private struct RecipientsPicker: View {
    @Environment(AppStore.self) private var store
    let personID: UUID

    var body: some View {
        let chosen = Set(store.checkupRecipientIDs(for: personID))
        let mine = store.myMemberIDs
        // Me once (not my old namesake profiles), then the others.
        let users = [store.me] + store.activeMembers.filter { !mine.contains($0.id) }
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(users) { member in
                    let ids = member.id == store.me.id ? mine : [member.id]
                    let on = !chosen.isDisjoint(with: ids)
                    Button {
                        var next = chosen
                        if on { next.subtract(ids) } else { next.insert(member.id) }
                        store.setCheckupRecipients(next.sorted { $0.uuidString < $1.uuidString }, for: personID)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: on ? "bell.fill" : "bell.slash")
                            Text(member.avatarEmoji)
                            Text(member.id == store.me.id ? "Já" : member.displayName).font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 11).padding(.vertical, 6)
                        .foregroundStyle(on ? Theme.onSelected : Theme.text)
                        .background(on ? AnyShapeStyle(Theme.selected) : AnyShapeStyle(Theme.subtle), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                if chosen.isEmpty {
                    Text("všichni").font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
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
                        .glass(Theme.card, in: Circle())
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
            .foregroundStyle(selected ? Theme.onSelected : Theme.text)
            .glass(selected ? AnyShapeStyle(Theme.selected) : AnyShapeStyle(Theme.card), in: Capsule(), solid: selected ? 1 : 0.82)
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
                .foregroundStyle(n == 0 ? Theme.muted : status.color.readable)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background((n == 0 ? Theme.muted : status.color).opacity(0.12),
                            in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
            }
        }
    }
}

/// One compact line per check-up: name, when it was and when it's next, coloured by state.
struct CheckupRow: View {
    @Environment(AppStore.self) private var store
    let checkup: Checkup

    var body: some View {
        let status = checkup.status(today: store.today)
        HStack(spacing: 10) {
            Circle().fill(status.color).frame(width: 9, height: 9)
                .accessibilityLabel(status.czech)
            VStack(alignment: .leading, spacing: 1) {
                Text(checkup.title).font(.body.weight(.semibold)).lineLimit(1)
                Text("naposledy \(Checkups.monthText(checkup.lastDate)) · interval \(checkup.intervalText)"
                     + (checkup.note.isEmpty ? "" : " · \(checkup.note)"))
                    .font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 1) {
                Text(Checkups.monthText(checkup.nextDate))
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(status == .ok ? Color.primary : status.color.readable)
                Text(status == .ok ? "další" : status.czech.lowercased())
                    .font(.caption2).foregroundStyle(status == .ok ? Theme.muted : status.color.readable)
            }
        }
        .padding(.vertical, 1)
        .contentShape(Rectangle())
    }
}

/// Month and year, without a day: check-ups are kept to the month.
struct MonthYearPicker: View {
    let title: String
    @Binding var date: LocalDate
    var latestYear: Int = LocalDate.today().year + 1

    private static let months = ["leden", "únor", "březen", "duben", "květen", "červen", "červenec", "srpen",
                                 "září", "říjen", "listopad", "prosinec"]

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Picker("Měsíc", selection: Binding(get: { date.month }, set: { date = LocalDate(date.year, $0, 1) })) {
                ForEach(1...12, id: \.self) { Text(Self.months[$0 - 1]).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
            Picker("Rok", selection: Binding(get: { date.year }, set: { date = LocalDate($0, date.month, 1) })) {
                ForEach((latestYear - 15...latestYear).reversed(), id: \.self) { Text(String($0)).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        }
    }
}

// MARK: - Add / edit

struct CheckupForm: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var checkup: Checkup
    @State private var lastDate = LocalDate.today().startOfMonth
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
        c.lastDate = lastDate
        c.intervalMonths = months
        return c
    }

    var body: some View {
        NavigationStack {
            NemoForm {
                NemoSection("Osoba") {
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
                                    .foregroundStyle(on ? Theme.onSelected : Theme.text)
                                    .background(on ? AnyShapeStyle(Theme.selected) : AnyShapeStyle(Theme.subtle), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                NemoSection("Lékař / prohlídka") {
                    TextField("např. Zubař, Dentální hygiena", text: $checkup.title, prompt: Theme.hint("např. Zubař, Dentální hygiena"))
                        .font(.title3)
                    SuggestionChips(items: Checkups.nameSuggestions, selected: checkup.title) { name in
                        checkup.title = name
                        // A new one gets the usual interval for it.
                        if isNew, let m = Checkups.suggestedInterval(for: name) { preset = m }
                    }
                }

                Section {
                    MonthYearPicker(title: "Poslední prohlídka", date: $lastDate)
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
                    Text("Opakovat každých").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Další termín \(Checkups.monthText(preview.nextDate)). "
                         + "Připomínka „objednat“ přijde \(AppStore.czechDate(preview.reminderDate)).").foregroundStyle(Theme.muted)
                }

                NemoSection("Poznámka") {
                    TextField("Nepovinné, např. telefon do ordinace", text: $checkup.note, prompt: Theme.hint("Nepovinné, např. telefon do ordinace"), axis: .vertical)
                        .lineLimit(1...4)
                }

                if !isNew {
                    Section {
                        Button { markingDone = true } label: {
                            Label("Označit jako absolvovanou", systemImage: "checkmark.circle.fill")
                        }
                        .tint(Theme.done.readable)
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Label("Smazat prohlídku", systemImage: "trash")
                        }
                    } footer: {
                        if !checkup.history.isEmpty {
                            Text("Dřívější prohlídky: " + checkup.history.reversed().prefix(6).map(Checkups.monthText).joined(separator: ", "))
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
                lastDate = checkup.lastDate.startOfMonth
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
                            .foregroundStyle(on ? Theme.onSelected : Theme.accent)
                            .background(on ? AnyShapeStyle(Theme.selected) : AnyShapeStyle(Theme.brand.opacity(0.12)), in: Capsule())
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
    @State private var date = LocalDate.today().startOfMonth

    var body: some View {
        NavigationStack {
            NemoForm {
                MonthYearPicker(title: "Kdy proběhla", date: $date, latestYear: LocalDate.today().year)
                let next = date.adding(months: checkup.intervalMonths)
                Label("Další termín \(Checkups.monthText(next))", systemImage: "calendar.badge.clock")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.done.readable)
            }
            .navigationTitle(checkup.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Absolvováno") {
                        store.markCheckupDone(checkup, on: date)
                        dismiss()
                        onDone()
                    }
                }
            }
        }
        .presentationDetents([.height(260), .medium])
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
            NemoForm {
                Section {
                    TextField("Jméno, např. Viki", text: $person.name, prompt: Theme.hint("Jméno, např. Viki")).font(.title3)
                }
                NemoSection("Ikonka") {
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
                        Text("Členové domácnosti jsou tu vždycky; přidávat a odebírat jde jen další osoby, např. děti.").foregroundStyle(Theme.muted)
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
            .tint(Theme.brand.readable)
        } else {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                let secret = row.label == "Rodné číslo" || row.label == "Číslo pojištěnce"
                HStack(alignment: .firstTextBaseline) {
                    Text(row.label).foregroundStyle(Theme.muted)
                    Spacer(minLength: 12)
                    Text(secret && !revealed ? String(repeating: "•", count: min(10, row.value.count)) : row.value)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                    if secret {
                        Button { revealed.toggle() } label: {
                            Image(systemName: revealed ? "eye.slash" : "eye").foregroundStyle(Theme.muted)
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
                .tint(Theme.brand.readable)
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
            NemoForm {
                Section {
                    Picker("Krevní skupina", selection: $info.bloodType) {
                        Text("Nevím").tag("")
                        ForEach(HealthInfo.bloodTypes, id: \.self) { Text($0).tag($0) }
                        if !info.bloodType.isEmpty && !HealthInfo.bloodTypes.contains(info.bloodType) {
                            Text(info.bloodType).tag(info.bloodType)
                        }
                    }
                    LabeledContent("Rodné číslo") {
                        TextField("000000/0000", text: $info.birthNumber, prompt: Theme.hint("000000/0000"))
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                    }
                }
                NemoSection("Pojištění") {
                    HStack {
                        TextField("Pojišťovna", text: $info.insurance, prompt: Theme.hint("Pojišťovna"))
                        Menu {
                            ForEach(HealthInfo.insurers, id: \.self) { name in
                                Button(name) { info.insurance = name }
                            }
                        } label: {
                            Image(systemName: "chevron.up.chevron.down")
                        }
                    }
                    TextField("Číslo pojištěnce (pokud se liší)", text: $info.insuranceNumber, prompt: Theme.hint("Číslo pojištěnce (pokud se liší)"))
                        .keyboardType(.numbersAndPunctuation)
                }
                NemoSection("Zdraví") {
                    TextField("Alergie", text: $info.allergies, prompt: Theme.hint("Alergie"), axis: .vertical)
                    TextField("Léky", text: $info.medications, prompt: Theme.hint("Léky"), axis: .vertical)
                    TextField("Diagnózy, chronická onemocnění", text: $info.conditions, prompt: Theme.hint("Diagnózy, chronická onemocnění"), axis: .vertical)
                    TextField("Kontakt v nouzi", text: $info.emergencyContact, prompt: Theme.hint("Kontakt v nouzi"))
                }
                Section {
                    ForEach($info.extra) { $field in
                        HStack {
                            TextField("Název", text: $field.label, prompt: Theme.hint("Název")).frame(maxWidth: 130)
                            Divider()
                            TextField("Hodnota", text: $field.value, prompt: Theme.hint("Hodnota"))
                        }
                    }
                    .onDelete { info.extra.remove(atOffsets: $0) }
                    Button {
                        info.extra.append(HealthInfo.Field(label: "", value: ""))
                    } label: {
                        Label("Přidat vlastní údaj", systemImage: "plus")
                    }
                } header: {
                    Text("Další údaje").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Např. očkovací průkaz, brýle, praktický lékař. Tyto údaje zůstávají jen u tebe (v tvém iCloudu) a s domácností se nesdílí.").foregroundStyle(Theme.muted)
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
