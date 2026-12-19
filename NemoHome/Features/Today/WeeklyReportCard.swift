import SwiftUI
import NemoCore

/// "Týden s Nemem": on Sunday and Monday on Today, any time from Statistics.
struct WeeklyReportCard: View {
    @Environment(AppStore.self) private var store
    let report: WeeklyReport
    var onClose: (() -> Void)? = nil
    @State private var note: String?
    @State private var asked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Týden s Nemem 🐠").font(.headline)
                Spacer()
                Text("\(CzechFormat.shortDate(report.start)) – \(CzechFormat.shortDate(report.end))")
                    .font(.caption).foregroundStyle(.secondary)
                if let onClose {
                    Button { withAnimation { onClose() } } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Zavřít shrnutí")
                }
            }
            if let note {
                Text(note).font(.subheadline)
            }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(report.facts, id: \.self) { line in
                    Label { Text(line) } icon: { Text("•").foregroundStyle(Theme.brand) }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(alignment: .top, spacing: 8) {
                Text("💡")
                Text(report.tip).font(.subheadline)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
        }
        .padding(.vertical, 4)
        .task(id: report.key) {
            guard !asked else { return }
            asked = true
            note = await NemoAI.weeklyNote(facts: report.facts, tip: report.tip)
        }
    }
}

/// The full weekly report, reachable from Statistics.
struct WeeklyReportView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            Section { WeeklyReportCard(report: store.weeklyReport) }
        }
        .nemoListStyle()
        .navigationTitle("Týdenní shrnutí")
    }
}
