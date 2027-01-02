import SwiftUI
import NemoCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// One chore idea from the on-device model.
struct AIChoreIdea: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let interval: ChoreInterval
}

/// Chore ideas for a room from Apple Intelligence, entirely on the iPhone (no data leaves it).
/// Needs iOS 26 and an iPhone with Apple Intelligence switched on; otherwise the section hides
/// and only the built-in suggestions show.
@MainActor
@Observable
final class AIRoomSuggester {
    enum Phase: Equatable {
        case idle, loading
        case ready([AIChoreIdea])
        case failed(String)
    }

    var phase: Phase = .idle

    /// True when the on-device model can be used right now.
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    /// Why it can't be used, for a hint under the section (nil when it can, or when the OS is too old).
    static var unavailableReason: String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return nil
            case .unavailable(.appleIntelligenceNotEnabled):
                return "Zapni Apple Intelligence v Nastavení, a NEMO ti navrhne úkoly na míru."
            case .unavailable(.modelNotReady):
                return "Apple Intelligence se ještě stahuje. Zkus to za chvíli."
            default: return nil
            }
        }
        #endif
        return nil
    }

    /// `seen`: what the camera recognised on a photo of the room (English Vision labels).
    func suggest(room: String, existing: [String], seen: [String] = []) async {
        phase = .loading
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            do {
                let session = LanguageModelSession(instructions: """
                    You help a Czech family plan recurring household chores. \
                    Always answer in Czech. Chore titles are short and start with a verb, \
                    like "Vytřít podlahu" or "Vyprat závěsy". Suggest realistic intervals.
                    """)
                let skip = existing.isEmpty ? "" : " Do not repeat these existing chores: \(existing.joined(separator: ", "))."
                let photo = seen.isEmpty ? "" : " A photo of the room shows: \(seen.joined(separator: ", ")). Base the chores on these things."
                let response = try await session.respond(
                    to: "Suggest 6 recurring chores for the room \"\(room)\".\(photo)\(skip)",
                    generating: GeneratedChores.self)
                let known = Set(existing.map { $0.lowercased() })
                var seen = Set<String>()
                let ideas = response.content.chores.compactMap { chore -> AIChoreIdea? in
                    let title = chore.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty, !known.contains(title.lowercased()), seen.insert(title.lowercased()).inserted
                    else { return nil }
                    return AIChoreIdea(title: title.capitalizedFirst,
                                       interval: FrequencyAdvisor.interval(forDays: min(365, max(1, chore.everyDays))))
                }
                phase = ideas.isEmpty ? .failed("Tentokrát nic nového nenapadlo. Zkus to znovu.") : .ready(ideas)
            } catch let error as LanguageModelSession.GenerationError {
                if case .unsupportedLanguageOrLocale = error {
                    phase = .failed("Apple Intelligence v tomto iPhonu zatím česky neumí.")
                } else {
                    phase = .failed("Návrhy se nepovedly: \(error.localizedDescription)")
                }
            } catch {
                phase = .failed("Návrhy se nepovedly: \(error.localizedDescription)")
            }
            return
        }
        #endif
        phase = .failed("Návrhy od AI potřebují iOS 26 a Apple Intelligence.")
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct GeneratedChores {
    @Guide(description: "Recurring household chores for the room, titles in Czech")
    var chores: [GeneratedChore]
}

@available(iOS 26.0, *)
@Generable
struct GeneratedChore {
    @Guide(description: "Short Czech chore title starting with a verb, e.g. Vytřít podlahu")
    var title: String
    @Guide(description: "How many days between repetitions, from 1 to 365")
    var everyDays: Int
}
#endif

/// "Nápady od AI" in a room's detail.
struct AIRoomSuggestionsSection: View {
    @Environment(AppStore.self) private var store
    let room: Room
    let existing: [String]
    @Binding var customizing: AIChoreIdea?
    @State private var suggester = AIRoomSuggester()

    var body: some View {
        if AIRoomSuggester.isAvailable {
            Section {
                switch suggester.phase {
                case .idle:
                    askButton("Navrhnout úkoly pro \(room.name.lowercased())")
                case .loading:
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Nemo přemýšlí… 🫧").foregroundStyle(Theme.muted)
                    }
                case .ready(let ideas):
                    ForEach(ideas.filter { idea in !existing.contains { $0.lowercased() == idea.title.lowercased() } }) { idea in
                        row(idea)
                    }
                    askButton("Další nápady")
                case .failed(let message):
                    Text(message).font(.footnote).foregroundStyle(Theme.muted)
                    askButton("Zkusit znovu")
                }
            } header: {
                Text("Nápady od AI ✨").foregroundStyle(Theme.muted)
            } footer: {
                Text("Navrhuje Apple Intelligence přímo v iPhonu, nic se neposílá ven.").foregroundStyle(Theme.muted)
            }
        } else if let reason = AIRoomSuggester.unavailableReason {
            NemoSection("Nápady od AI ✨") {
                Text(reason).font(.footnote).foregroundStyle(Theme.muted)
            }
        }
    }

    private func askButton(_ title: String) -> some View {
        Button {
            Task { await suggester.suggest(room: room.name, existing: existing) }
        } label: {
            Label(title, systemImage: "sparkles")
        }
    }

    private func row(_ idea: AIChoreIdea) -> some View {
        HStack {
            Button { customizing = idea } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(idea.title).foregroundStyle(.primary)
                    Text(idea.interval.czech).font(.caption).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                let task = TaskItem(kind: .home, title: idea.title, roomID: room.id,
                                    recurrence: idea.interval.rule(from: store.today), isShared: true)
                store.addTask(task, date: store.today)
            } label: {
                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.home)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Přidat \(idea.title)")
        }
    }
}


/// Short texts written by the on-device model (nil when it isn't available).
enum NemoAI {
    /// Retells the week's facts as a friendly note from Nemo, in Czech.
    static func weeklyNote(facts: [String], tip: String) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            let session = LanguageModelSession(instructions: """
                You are Nemo, a cheerful little clownfish in a Czech family's household app. \
                Write in Czech, 2 or 3 short warm sentences, informal (tykání), at most one emoji. \
                Use only the facts given, never invent numbers.
                """)
            let prompt = "Facts about this week:\n" + facts.joined(separator: "\n") + "\nTip for next week: " + tip
                + "\nWrite a short weekly note from Nemo."
            if let response = try? await session.respond(to: prompt) {
                let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                return text.isEmpty ? nil : text
            }
        }
        #endif
        return nil
    }
}
