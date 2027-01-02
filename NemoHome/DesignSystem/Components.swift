import SwiftUI
import NemoCore

/// Rounded card used for every section on Today and in details.
struct Card<Content: View>: View {
    var padding: CGFloat = Theme.padding
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

struct SectionHeader: View {
    let title: String
    var symbol: String? = nil
    var color: Color = Theme.muted
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol).foregroundStyle(color)
            }
            Text(title).font(.serif(25))
            Spacer()
            if let trailing {
                Text(trailing).font(.subheadline).foregroundStyle(Theme.muted).monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 8
    var color: Color = Theme.brand

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.5), value: progress)
        }
        .accessibilityLabel("Dokončeno \(Int(progress * 100)) procent")
    }
}

struct MemberAvatar: View {
    let member: HouseholdMember
    var size: CGFloat = 24

    var body: some View {
        Text(member.avatarEmoji)
            .font(.system(size: size * 0.6))
            .frame(width: size, height: size)
            .background(Color(hex: member.colorHex).opacity(0.25), in: Circle())
            .overlay(Circle().stroke(Color(hex: member.colorHex), lineWidth: 1.5))
            .accessibilityLabel(member.displayName)
    }
}

struct Chip: View {
    let text: String
    var symbol: String? = nil
    var color: Color = Theme.muted

    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol) }
            Text(text).lineLimit(1)
        }
        .font(.caption2)
        .foregroundStyle(color.readable)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(color.opacity(0.14), in: Capsule())
    }
}

/// Bottom toast with an optional Undo button. Disappears by itself.
struct ToastView: View {
    let toast: AppStore.Toast
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(toast.message)
                .font(.subheadline)
                .lineLimit(2)
            Spacer(minLength: 0)
            if toast.canUndo {
                // As tall as the toast and a bit wider than the word, so a finger can't miss it.
                Button(action: undo) {
                    Text("Zpět")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 16)
                        .frame(minWidth: 64, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .padding(.vertical, -12)
                .padding(.trailing, -16)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(Theme.brand.opacity(0.25), lineWidth: 1))
        .shadow(color: Theme.brand.opacity(0.18), radius: 12, y: 4)
        .padding(.horizontal)
    }
}

/// Picks a date for "Odložit na konkrétní datum" or moving in the calendar.
struct DatePickSheet: View {
    let title: String
    let initial: LocalDate
    /// Earlier days can't be picked.
    let earliest: LocalDate
    let onPick: (LocalDate) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            DatePicker(title, selection: $date, in: earliest.startOfDay()..., displayedComponents: .date)
                .datePickerStyle(.graphical)
                .environment(\.locale, CzechFormat.locale)
                .padding()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Přesunout") {
                            onPick(LocalDate(date: date))
                            dismiss()
                        }
                    }
                }
        }
        .refreshesClock()
        .presentationDetents([.medium, .large])
        .onAppear { date = initial.startOfDay() }
    }
}

/// Simple empty state inside a card.
struct EmptyHint: View {
    let text: String
    var symbol: String = "checkmark.circle"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.done)
                .symbolEffect(.bounce, value: text)
            Text(text).foregroundStyle(Theme.muted)
        }
        .font(.subheadline)
        .padding(.vertical, 4)
    }
}

/// Grid of small squares for a habit's history (done / skipped / missed / paused).
struct HabitHeatmap: View {
    let habit: Habit
    let days: [LocalDate]
    let status: (LocalDate) -> HabitDayStatus
    var cell: CGFloat = 14

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 4), count: 7), spacing: 4) {
            ForEach(days, id: \.self) { day in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(color(for: status(day)))
                    .frame(width: cell, height: cell)
                    .accessibilityLabel("\(CzechFormat.shortDate(day)): \(label(for: status(day)))")
            }
        }
    }

    func color(for status: HabitDayStatus) -> Color {
        let base = Color(hex: habit.colorHex)
        switch status {
        case .done: return base
        case .partial: return base.opacity(0.5)
        case .skipped: return Theme.skipped.opacity(0.5)
        case .missed: return Theme.overdue.opacity(0.35)
        case .paused: return Theme.subtle
        case .pending: return base.opacity(0.15)
        case .notScheduled: return Theme.subtle.opacity(0.5)
        }
    }

    func label(for status: HabitDayStatus) -> String {
        switch status {
        case .done: return "splněno"
        case .partial: return "částečně"
        case .skipped: return "přeskočeno"
        case .missed: return "nesplněno"
        case .paused: return "pozastaveno"
        case .pending: return "čeká"
        case .notScheduled: return "nenaplánováno"
        }
    }
}

/// Legend for heatmaps and the calendar.
struct StatusLegend: View {
    var items: [(String, Color)] = [
        ("Splněno", Theme.done), ("Přeskočeno", Theme.skipped), ("Nesplněno", Theme.overdue), ("Odloženo", Theme.postponed),
    ]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(items.indices, id: \.self) { i in
                HStack(spacing: 4) {
                    Circle().fill(items[i].1).frame(width: 8, height: 8)
                    Text(items[i].0)
                }
            }
        }
        .font(.caption2)
        .foregroundStyle(Theme.muted)
    }
}

extension View {
    /// Sets `isWide` when the screen is wider than tall and wide enough for two columns
    /// (any iPhone on its side, an unfolded or large phone). Measured, not guessed from size classes,
    /// which stay "regular" on some wide screens.
    func tracksWideLayout(_ isWide: Binding<Bool>) -> some View {
        modifier(WideLayoutTracker(isWide: isWide))
    }

    /// The app's soft background behind a List or Form.
    /// `background: false` when several lists share one background (landscape columns).
    /// `rowHeight`: the smallest row (Dnes and Členové draw their own rows, so they need almost none).
    func nemoListStyle(background: Bool = true, rowHeight: CGFloat = 36) -> some View {
        scrollContentBackground(.hidden)
            .background { if background { SeaBackground() } }
            .listSectionSpacing(.compact)
            .environment(\.defaultMinListRowHeight, rowHeight)
    }
}

/// The app's List: cards in the colours of the time of day on the sea, rows with room to breathe.
/// Every page that isn't built from `cardRow` uses it, so subpages look like the tabs.
struct NemoList<Content: View>: View {
    /// False when several lists share one background (landscape columns).
    var background = true
    @ViewBuilder var content: Content

    var body: some View {
        List { Group { content }.listRowBackground(Theme.card) }
            .nemoListStyle(background: background, rowHeight: 52)
            .listSectionSpacing(18)
    }
}

/// A section with a name above it, in a colour that can be read on the page's background.
struct NemoSection<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        Section { content } header: { Text(title).foregroundStyle(Theme.muted) }
    }
}

/// The same for forms.
struct NemoForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form { Group { content }.listRowBackground(Theme.card) }
            .nemoListStyle(rowHeight: 52)
            .listSectionSpacing(18)
    }
}

// MARK: - Cards made of list rows

/// One card drawn by several list rows, so swiping and dragging keep working: a title row on top,
/// rows on a slightly darker tile inside, and a thin closing row at the bottom.
enum CardRowPart {
    case title, row, plain, bottom, single
}

extension View {
    func cardRow(_ part: CardRowPart) -> some View {
        let insets: EdgeInsets = switch part {
        case .title: EdgeInsets(top: 14, leading: 18, bottom: 6, trailing: 18)
        // Room above and below the text, so the rows don't feel crammed (her wish).
        case .row: EdgeInsets(top: 14, leading: 24, bottom: 14, trailing: 22)
        case .plain: EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 18)
        case .bottom: EdgeInsets()
        case .single: EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18)
        }
        return self
            .listRowSeparator(.hidden)
            .listRowInsets(insets)
            .listRowBackground(CardRowBackground(part: part))
    }
}

/// "🏡 Domov" on top of a card.
struct CardTitle<Trailing: View>: View {
    let emoji: String
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 9) {
            Text(emoji).font(.callout).accessibilityHidden(true)
            Text(title).font(.serif(26)).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing
        }
    }
}

extension CardTitle where Trailing == EmptyView {
    init(emoji: String, title: String) {
        self.init(emoji: emoji, title: title) { EmptyView() }
    }
}

/// The closing row of a card.
struct CardBottom: View {
    /// As high as its corners are round, and those are the same as at the top (her wish).
    static let height: CGFloat = Theme.corner

    var body: some View {
        Color.clear.frame(height: Self.height).cardRow(.bottom).accessibilityHidden(true)
    }
}

/// A room's icon the way Apple draws them in Settings or Home: a white, filled SF Symbol
/// on a rounded square in the room's colour.
struct RoomIconBadge: View {
    let room: Room
    var size: CGFloat = 38

    var body: some View {
        let color = Color(hex: room.colorHex)
        Image(systemName: Self.filled(room.symbolName))
            .font(.system(size: size * 0.48, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }

    /// "sofa" → "sofa.fill" when iOS has the filled one.
    static func filled(_ name: String) -> String {
        guard !name.hasSuffix(".fill") else { return name }
        let fill = name + ".fill"
        return UIImage(systemName: fill) != nil ? fill : name
    }
}

enum WideLayout {
    /// Two columns only when the app is on its side (she wants them only in landscape, even on a big
    /// or unfolded iPhone held upright) and this view is wide enough.
    @MainActor static func isWide(viewWidth: CGFloat) -> Bool {
        viewWidth >= 560 && isLandscape(fallbackWidth: viewWidth)
    }

    /// On an iPhone the interface orientation decides; on an iPad (split view, Stage Manager)
    /// the app's window. The window size alone was read mid-rotation and stayed stale (0.26.5:
    /// Dnes lost its two columns on its side).
    @MainActor static func isLandscape(fallbackWidth: CGFloat) -> Bool {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return true
        }
        let orientation = scene.effectiveGeometry.interfaceOrientation
        if scene.traitCollection.userInterfaceIdiom == .phone, orientation != .unknown {
            return orientation.isLandscape
        }
        guard let window = scene.keyWindow ?? scene.windows.first else { return true }
        return window.bounds.width > window.bounds.height
    }
}

/// Keeps `isWide` right: measured when this view's size changes, and checked again a moment later
/// and after each rotation, because the orientation isn't always final yet while the layout runs.
private struct WideLayoutTracker: ViewModifier {
    @Binding var isWide: Bool
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
                width = newWidth
                update()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { update() }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { update() }
            }
    }

    private func update() {
        let wide = WideLayout.isWide(viewWidth: width)
        if wide != isWide { isWide = wide }
    }
}
