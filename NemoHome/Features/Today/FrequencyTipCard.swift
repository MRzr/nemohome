import SwiftUI
import NemoCore

/// "Nápad od Nema": a recurring task that keeps being postponed could be done less often.
struct FrequencyTipCard: View {
    @Environment(AppStore.self) private var store
    let suggestion: FrequencySuggestion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("💡").font(.title3)
                Text("Nápad od Nema").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brand.readable)
            }
            Text("„\(suggestion.title)“ často odkládáš.")
                .font(.body.weight(.medium))
            Text(suggestion.czechReason)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
            HStack {
                Button {
                    withAnimation { store.applyFrequency(suggestion) }
                } label: {
                    Text(suggestion.suggested.czech)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Theme.home.opacity(0.18), in: Capsule())
                }
                .buttonStyle(.plain)
                Button {
                    withAnimation { store.dismissFrequency(suggestion) }
                } label: {
                    Text("Nechat \(suggestion.current.czech.lowercased())")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }
}
