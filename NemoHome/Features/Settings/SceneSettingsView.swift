import SwiftUI
import WidgetKit
import NemoCore

/// Nastavení › Vzhled › Prostředí: where Nemo lives. The time of day changes by itself.
struct SceneSettingsView: View {
    @AppStorage(DayTime.sunKey, store: .shared) private var bySun = true

    var body: some View {
        let look = Look.shared
        ScrollView {
            VStack(spacing: 16) {
                Card(padding: 18) {
                    Text("Prostředí").font(.serif(26)).foregroundStyle(Theme.text).padding(.bottom, 14)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130, maximum: 260), spacing: 14)], spacing: 16) {
                        ForEach(SceneEnvironment.allCases) { place in
                            tile(place, isOn: place == look.environment, time: look.time)
                        }
                    }
                }
                Card(padding: 18) {
                    Text("Mění se samo během dne").font(.serif(26)).foregroundStyle(Theme.text).padding(.bottom, 14)
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(DayTime.allCases) { time in
                            VStack(spacing: 7) {
                                SceneStrip(environment: look.environment, time: time)
                                    .frame(height: 96)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                Text(time.title)
                                    .font(.caption.weight(time == look.time ? .semibold : .regular))
                                    .foregroundStyle(time == look.time ? Theme.text : Theme.muted)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    Toggle("Podle skutečného slunce", isOn: $bySun)
                        .foregroundStyle(Theme.text)
                        .padding(.top, 14)
                        .onChange(of: bySun) { _, _ in
                            Look.shared.refresh()
                            WidgetCenter.shared.reloadAllTimelines()
                        }
                    Text(times)
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 8)
                }
            }
            .padding()
            .padding(.bottom, 80)
        }
        .background(SeaBackground())
        .navigationTitle("Prostředí")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: look.environment)
    }

    /// "Dnes ráno od 7:29, den od 10:00, …". Reads `bySun`, so it changes with the switch.
    private var times: String {
        let now = Date()
        func at(_ time: DayTime) -> String { DayTime.begins(time, on: now).formatted }
        return (bySun ? "Dnes" : "Každý den") + " ráno od \(at(.rano)), den od \(at(.den)), západ slunce od \(at(.zapad)) a noc od \(at(.noc))."
            + (bySun ? " Počítá se z data, poloha není potřeba." : "")
    }

    private func tile(_ place: SceneEnvironment, isOn: Bool, time: DayTime) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.3)) { Look.shared.environment = place }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                SceneStrip(environment: place, time: time)
                    .frame(height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Theme.accent, lineWidth: isOn ? 3 : 0)
                    }
                    .overlay(alignment: .topTrailing) {
                        if isOn {
                            Image(systemName: "checkmark")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 28, height: 28)
                                .glass(Theme.card, in: Circle())
                                .padding(10)
                        }
                    }
                Text(place.title)
                    .font(.subheadline.weight(isOn ? .semibold : .regular))
                    .foregroundStyle(Theme.text)
                    .padding(.leading, 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(place.title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
