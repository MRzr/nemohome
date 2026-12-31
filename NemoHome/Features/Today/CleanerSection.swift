import SwiftUI
import NemoCore

/// "Pro uklízečku" on Today, right under Domov: a list of its own, apart from the chores.
/// One tap copies everything still open as text for a message and empties the list. The heading
/// folds the whole section. Ticked-off tasks wait under "Hotovo",
/// so they can go back on the list for the next cleaning.
struct CleanerSection: View {
    @Environment(AppStore.self) private var store
    @State private var text = ""
    @State private var editing: CleanerTask?
    @State private var editedText = ""
    @State private var showsDone = false
    @AppStorage("cleanerSectionOpen") private var isOpen = true
    @FocusState private var typing: Bool

    var body: some View {
        let open = store.cleanerTasks.open
        let done = store.cleanerTasks.done
        Section {
            if isOpen {
                content(open: open, done: done)
            } else {
                // Keeps the section (and its heading) in the list while folded.
                Button { fold() } label: {
                    Text(open.isEmpty ? "Seznam je prázdný" : Czech.count(open.count, "úkol", "úkoly", "úkolů"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Rozbalí seznam pro uklízečku")
            }
        } header: {
            header(hasOpen: !open.isEmpty)
        }
    }

    private func fold() { withAnimation(.snappy) { isOpen.toggle() } }

    @ViewBuilder private func content(open: [CleanerTask], done: [CleanerTask]) -> some View {
        ForEach(open) { task in row(task) }
        addField
        if !open.isEmpty {
            Button { withAnimation { store.copyCleanerList() } } label: {
                Label("Zkopírovat a vyprázdnit", systemImage: "doc.on.doc")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        if !done.isEmpty {
            Button { withAnimation(.snappy) { showsDone.toggle() } } label: {
                HStack {
                    Text("Hotovo (\(done.count))")
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .rotationEffect(.degrees(showsDone ? 0 : -90))
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showsDone {
                ForEach(done) { task in row(task) }
                Button("Smazat hotové", role: .destructive) {
                    withAnimation { store.deleteDoneCleanerTasks() }
                }
                .font(.subheadline)
            }
        }
    }

    private func header(hasOpen: Bool) -> some View {
        HStack {
            Button { fold() } label: {
                HStack(spacing: 6) {
                    Label { Text("Pro uklízečku") } icon: { Text("🧽") }
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .rotationEffect(.degrees(isOpen ? 0 : -90))
                }
                .foregroundStyle(Theme.brand)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Sbalí seznam" : "Rozbalí seznam")
            Spacer()
            if hasOpen && isOpen {
                Button("Vše hotovo") { withAnimation { store.completeAllCleanerTasks() } }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline.weight(.semibold))
        .textCase(nil)
    }

    private var addField: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle").font(.title3).foregroundStyle(Theme.brand)
            TextField("Připsat úkol…", text: $text)
                .focused($typing)
                .submitLabel(.done)
                .onSubmit(add)
            if !text.isEmpty {
                Button("Přidat", action: add)
                    .buttonStyle(.borderless)
                    .fontWeight(.semibold)
            }
        }
        .alert("Upravit úkol", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("Úkol", text: $editedText)
            Button("Uložit") {
                if let task = editing { store.renameCleanerTask(task.id, to: editedText) }
                editing = nil
            }
            Button("Zrušit", role: .cancel) { editing = nil }
        }
    }

    private func add() {
        let title = text
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        text = ""
        withAnimation { store.addCleanerTask(title) }
        // Ready for the next one.
        typing = true
    }

    private func row(_ task: CleanerTask) -> some View {
        HStack(spacing: 8) {
            Button { withAnimation { store.toggleCleanerTask(task.id) } } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Theme.done : Theme.brand)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isDone ? "Vrátit na seznam" : "Označit jako hotové")
            Button {
                if task.isDone { withAnimation { store.toggleCleanerTask(task.id) } } else { edit(task) }
            } label: {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { withAnimation { store.deleteCleanerTask(task.id) } } label: {
                Label("Smazat", systemImage: "trash")
            }
        }
        .contextMenu {
            Button { edit(task) } label: { Label("Upravit", systemImage: "pencil") }
            Button(role: .destructive) { withAnimation { store.deleteCleanerTask(task.id) } } label: {
                Label("Smazat", systemImage: "trash")
            }
        }
    }

    private func edit(_ task: CleanerTask) {
        editedText = task.title
        editing = task
    }
}
