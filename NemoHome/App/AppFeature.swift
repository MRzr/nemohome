import SwiftUI

/// Parts of the app each person can switch off in Settings › Funkce (on this iPhone only).
/// Every new feature gets its own switch here.
enum AppFeature: String, CaseIterable, Identifiable {
    case shopping, listImport, cloudDictation, loyaltyCards, goals, occasions, challenges, aquarium, weeklyReport, tips

    var id: String { rawValue }
    /// The UserDefaults key, for @AppStorage.
    var key: String { "feature." + rawValue }

    var title: String {
        switch self {
        case .shopping: return "Nákupní seznam"
        case .listImport: return "Import nákupu (Cookidoo)"
        case .cloudDictation: return "Diktování přes Claude"
        case .loyaltyCards: return "Věrnostní karty"
        case .goals: return "Cíle a předsevzetí"
        case .occasions: return "Narozeniny a výročí"
        case .challenges: return "Sezónní výzvy"
        case .aquarium: return "Nemovo akvárko"
        case .weeklyReport: return "Týden s Nemem"
        case .tips: return "Nápady od Nema"
        }
    }

    var symbol: String {
        switch self {
        case .shopping: return "cart.fill"
        case .listImport: return "square.and.arrow.down"
        case .cloudDictation: return "waveform.badge.magnifyingglass"
        case .loyaltyCards: return "wallet.pass.fill"
        case .goals: return "target"
        case .occasions: return "gift.fill"
        case .challenges: return "snowflake"
        case .aquarium: return "fish.fill"
        case .weeklyReport: return "calendar.badge.clock"
        case .tips: return "lightbulb.fill"
        }
    }

    var detail: String {
        switch self {
        case .shopping: return "Záložka Nákup, řádek na Dnes a nákup v ranním souhrnu."
        case .listImport: return "Nákupní seznam z Cookidoo nebo jiné aplikace: Sdílet › NEMO home, nebo vložit zkopírovaný text v Nákupu."
        case .cloudDictation: return "Nadiktovaný nákup upraví Claude v cloudu a u neznámých položek odhadne oddělení a ikonku (když iPhone nemá Apple Intelligence). Potřebuje API klíč níže."
        case .loyaltyCards: return "Karty a upozornění u obchodu. Bez nákupního seznamu mají vlastní záložku."
        case .goals: return "Záložka Cíle, check-in na Dnes a jeho připomenutí."
        case .occasions: return "Karta na Dnes, seznam v Domově a připomenutí."
        case .challenges: return "Nabídky Vánoc, Velikonoc a dalších výzev na Dnes."
        case .aquarium: return "Akvárko ve Statistikách."
        case .weeklyReport: return "Nedělní shrnutí týdne a jeho upozornění."
        case .tips: return "Tipy na jinou frekvenci úkolů na Dnes."
        }
    }

    var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
}

/// Settings › Funkce.
struct FeaturesSettingsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Form {
            Section {
                ForEach(AppFeature.allCases) { feature in
                    FeatureToggle(feature: feature)
                }
            } footer: {
                Text("Vypnutá funkce zmizí jen v tomto iPhonu. Data zůstávají uložená, po zapnutí je najdeš zase na svém místě.")
            }
            Section {
                NavigationLink {
                    ClaudeKeySettingsView()
                } label: {
                    LabeledContent {
                        Text(ClaudeKey.masked == nil ? "Nenastaveno" : "Klíč uložen")
                    } label: {
                        Label("Claude (AI v cloudu)", systemImage: "key.fill")
                    }
                }
            } footer: {
                Text("Pro diktování nákupu na iPhonu bez Apple Intelligence.")
            }
        }
        .navigationTitle("Funkce")
    }
}

private struct FeatureToggle: View {
    @Environment(AppStore.self) private var store
    let feature: AppFeature
    @AppStorage private var on: Bool

    init(feature: AppFeature) {
        self.feature = feature
        _on = AppStorage(wrappedValue: true, feature.key)
    }

    var body: some View {
        Toggle(isOn: $on) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(feature.title)
                    Text(feature.detail).font(.caption).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: feature.symbol)
            }
        }
        .onChange(of: on) { _, _ in store.scheduleNotifications() }
    }
}
