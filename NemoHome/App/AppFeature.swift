import SwiftUI
import CoreLocation
import NemoCore

/// Parts of the app each person can switch off in Settings › Funkce (on this iPhone only).
/// Every new feature gets its own switch here.
enum AppFeature: String, CaseIterable, Identifiable {
    case choreTurns, shopping, shoppingSale, shopWidget, listImport, cloudDictation, loyaltyCards, goals, goalSplit, goalSteps, goalLookback, occasions, together, cleaner, checkups, challenges, aquarium, shakeAquarium, weeklyReport, tips, autoBackup

    var id: String { rawValue }
    /// The UserDefaults key, for @AppStorage.
    var key: String { "feature." + rawValue }

    var title: String {
        switch self {
        case .shopping: return "Nákupní seznam"
        case .shoppingSale: return "Nákup až ve slevě"
        case .shopWidget: return "Nákup na zamčené obrazovce"
        case .listImport: return "Import nákupu (Cookidoo)"
        case .cloudDictation: return "Diktování přes Claude"
        case .loyaltyCards: return "Věrnostní karty"
        case .goals: return "Cíle a předsevzetí"
        case .goalSplit: return "Rozdělení cíle na části"
        case .goalSteps: return "Kroky cílů na Dnes"
        case .goalLookback: return "Ohlédnutí za měsícem a rokem"
        case .occasions: return "Narozeniny a výročí"
        case .together: return "Dny spolu"
        case .cleaner: return "Pro uklízečku"
        case .checkups: return "Preventivní prohlídky"
        case .challenges: return "Sezónní výzvy"
        case .aquarium: return "Nemovo akvárko"
        case .weeklyReport: return "Týden s Nemem"
        case .shakeAquarium: return "Zatřes akvárkem"
        case .tips: return "Nápady od Nema"
        case .choreTurns: return "Střídání úkolů"
        case .autoBackup: return "Automatická záloha"
        }
    }

    var symbol: String {
        switch self {
        case .shopping: return "cart.fill"
        case .shoppingSale: return "percent"
        case .shopWidget: return "lock.iphone"
        case .listImport: return "square.and.arrow.down"
        case .cloudDictation: return "waveform.badge.magnifyingglass"
        case .loyaltyCards: return "wallet.pass.fill"
        case .goals: return "target"
        case .goalSplit: return "chart.pie.fill"
        case .goalSteps: return "flag.fill"
        case .goalLookback: return "binoculars.fill"
        case .occasions: return "gift.fill"
        case .together: return "heart.fill"
        case .cleaner: return "bubbles.and.sparkles.fill"
        case .checkups: return "stethoscope"
        case .challenges: return "snowflake"
        case .aquarium: return "fish.fill"
        case .weeklyReport: return "calendar.badge.clock"
        case .shakeAquarium: return "iphone.radiowaves.left.and.right"
        case .tips: return "lightbulb.fill"
        case .choreTurns: return "arrow.triangle.2.circlepath"
        case .autoBackup: return "clock.arrow.circlepath"
        }
    }

    var detail: String {
        switch self {
        case .shopping: return "Záložka Nákup, řádek na Dnes a nákup v ranním souhrnu."
        case .shoppingSale: return "Přepínač „Až bude ve slevě“ v detailu položky a kolečko % v rohu dlaždice."
        case .shopWidget: return "Widget na zamčené obrazovce ukáže nákupní seznam, jen když jsi v obchodě (pobočky vybrané u věrnostních karet). Potřebuje polohu Vždy."
        case .listImport: return "Nákupní seznam z Cookidoo nebo jiné aplikace: Sdílet › NEMO home, nebo vložit zkopírovaný text v Nákupu."
        case .cloudDictation: return "Nadiktovaný nákup upraví Claude v cloudu a u neznámých položek odhadne oddělení a ikonku (když iPhone nemá Apple Intelligence). Potřebuje API klíč níže."
        case .loyaltyCards: return "Karty a upozornění u obchodu. Bez nákupního seznamu mají vlastní záložku."
        case .goals: return "Záložka Cíle, check-in na Dnes a jeho připomenutí."
        case .goalSplit: return "Roční číslo rozdělí Nemo na čtvrtletí, čtvrtletní na měsíce. Co se nestihne, rozpočítá do zbytku."
        case .goalSteps: return "Nejbližší krok s termínem se ukáže na Dnes."
        case .goalLookback: return "Co vyšlo, co nejčastěji bránilo a co si vzít dál. V Cílech a na začátku měsíce i na Dnes."
        case .occasions: return "Karta na Dnes, seznam v Domově a připomenutí."
        case .together: return "Kolik dní jste spolu a kolik v manželství. V Další a jako widget na ploše i zamčené obrazovce."
        case .cleaner: return "Samostatný seznam na Dnes pod úkoly doma, který jde jedním klepnutím zkopírovat. Do statistik se nepočítá."
        case .checkups: return "Přehled prohlídek celé rodiny v Další a připomínka „objednat“ měsíc před termínem."
        case .challenges: return "Nabídky Vánoc, Velikonoc a dalších výzev na Dnes."
        case .aquarium: return "Akvárko ve Statistikách."
        case .weeklyReport: return "Nedělní shrnutí týdne a jeho upozornění."
        case .shakeAquarium: return "Když zatřeseš telefonem, v akvárku se rozbouří voda a Nemo se zamotá."
        case .tips: return "Tipy na jinou frekvenci úkolů na Dnes."
        case .choreTurns: return "U domácího úkolu pro víc lidí jde zapnout, že se na něm střídáte. Úkoly, které se už střídají, se střídají dál."
        case .autoBackup: return "Jednou denně uloží celou domácnost do tohoto iPhonu (14 dní zpět). Obnovíš ji v Nastavení › Data › Automatické zálohy."
        }
    }

    var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
}

/// Settings › Funkce.
struct FeaturesSettingsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        NemoForm {
            Section {
                ForEach(AppFeature.allCases) { feature in
                    FeatureToggle(feature: feature)
                }
            } footer: {
                Text("Vypnutá funkce zmizí jen v tomto iPhonu. Data zůstávají uložená, po zapnutí je najdeš zase na svém místě.").foregroundStyle(Theme.muted)
            }
            ShopWidgetLocationSection()
            Section {
                NavigationLink {
                    ClaudeKeySettingsView()
                } label: {
                    LabeledContent {
                        Text(ClaudeKey.masked == nil ? "Nenastaveno" : "Klíč uložen").foregroundStyle(Theme.muted)
                    } label: {
                        Label("Claude (AI v cloudu)", systemImage: "key.fill")
                    }
                }
            } footer: {
                Text("Pro diktování nákupu na iPhonu bez Apple Intelligence.").foregroundStyle(Theme.muted)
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
                    Text(feature.detail).font(.caption).foregroundStyle(Theme.muted)
                }
            } icon: {
                Image(systemName: feature.symbol)
            }
        }
        .onChange(of: on) { _, _ in store.scheduleNotifications() }
    }
}

/// Settings › Funkce: what the lock screen shopping widget needs (location "Always" and shops to watch).
private struct ShopWidgetLocationSection: View {
    @Environment(AppStore.self) private var store
    @AppStorage(AppFeature.shopWidget.key) private var on = true
    @State private var status = LoyaltyReminders.shared.authorizationStatus

    private var shopCount: Int {
        Set(store.visibleLoyaltyCards.flatMap { card in (card.places ?? []).map(\.id) }).count
    }

    var body: some View {
        if on {
            Section {
                LabeledContent("Poloha") {
                    Text(status == .authorizedAlways ? "Vždy ✓" : status == .authorizedWhenInUse ? "Jen při používání" : "Nepovolena")
                        .foregroundStyle(status == .authorizedAlways ? Theme.done.readable : Theme.overdue.readable)
                }
                LabeledContent("Hlídané obchody") { Text("\(min(shopCount, 20))").foregroundStyle(Theme.muted) }
                if status != .authorizedAlways {
                    Button { LoyaltyReminders.shared.requestAlways() } label: {
                        Label("Povolit polohu Vždy", systemImage: "location.fill")
                    }
                    if status == .authorizedWhenInUse || status == .denied {
                        Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                            Label("Otevřít Nastavení iPhonu", systemImage: "gear")
                        }
                    }
                }
            } header: {
                Text("Nákup na zamčené obrazovce").foregroundStyle(Theme.muted)
            } footer: {
                Text("Přidej widget NEMO „Nákup v obchodě“ na zamčenou obrazovku. Ukáže seznam, jen když jsi v obchodě, a po odchodu (nejpozději za 2 hodiny) zase zmizí. Obchody jsou pobočky vybrané u věrnostních karet. Když iPhone nenabídne Vždy, zvol v Nastavení › NEMO home › Poloha „Vždy“.").foregroundStyle(Theme.muted)
            }
            .onReceive(NotificationCenter.default.publisher(for: .nemoLocationAuthorizationChanged)) { _ in
                status = LoyaltyReminders.shared.authorizationStatus
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                status = LoyaltyReminders.shared.authorizationStatus
            }
        }
    }
}

extension Notification.Name {
    static let nemoLocationAuthorizationChanged = Notification.Name("nemoLocationAuthorizationChanged")
}
