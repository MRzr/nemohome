import SwiftUI
import NemoCore

/// What the + button creates.
enum NewItemKind: String, CaseIterable, Identifiable {
    case habit = "Návyk"
    case reminder = "Osobní úkol"
    case home = "Domácnost"
    var id: String { rawValue }
}

/// The + button opens the full form straight away; the type can be switched at the top.
struct NewItemView: View {
    @State private var kind: NewItemKind
    var date: LocalDate?

    init(initial: NewItemKind, date: LocalDate? = nil) {
        _kind = State(initialValue: initial)
        self.date = date
    }

    var body: some View {
        switch kind {
        case .habit:
            HabitFormView(existing: nil, typeSwitch: $kind)
        case .reminder:
            TaskFormView(mode: .new(.reminder, date: date), typeSwitch: $kind).id(NewItemKind.reminder)
        case .home:
            TaskFormView(mode: .new(.home, date: date), typeSwitch: $kind).id(NewItemKind.home)
        }
    }
}

/// The type switch shown as the first row of a new-item form.
struct TypeSwitchSection: View {
    @Binding var kind: NewItemKind

    var body: some View {
        Section {
            Picker("Typ", selection: $kind) {
                ForEach(NewItemKind.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }
}
