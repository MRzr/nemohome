import SwiftUI
import Speech
import AVFoundation
import NemoCore

/// Live Czech speech-to-text for the shopping list. Uses Apple's Speech framework and stays on
/// the phone when the device supports on-device recognition (all recent iPhones do for Czech).
@Observable @MainActor
final class ShoppingDictation {
    var transcript = ""
    var isListening = false
    var problem: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "cs-CZ"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    /// What was said before the current stretch of speech: earlier taps on the microphone, and
    /// earlier sentences when the recognizer starts over after a pause. Never overwritten.
    private var committed = ""
    /// The current stretch as last reported (to notice when the recognizer starts over).
    private var current = ""

    /// Words the recognizer should expect: the household's own items, then the catalogue.
    var hints: [String] = []

    func start() async {
        problem = nil
        // Tapping the microphone again adds to what's already there.
        committed = transcript
        current = ""
        guard await Self.speechAllowed() else {
            problem = "Povol rozpoznávání řeči v Nastavení › NEMO home."
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            problem = "Povol mikrofon v Nastavení › NEMO home."
            return
        }
        guard let recognizer, recognizer.isAvailable else {
            problem = "Rozpoznávání češtiny teď není k dispozici."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.addsPunctuation = true
            request.taskHint = .dictation
            request.contextualStrings = Array(hints.prefix(100))
            if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.feeder(request))
            engine.prepare()
            try engine.start()
            isListening = true

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let finished = error != nil || (result?.isFinal ?? false)
                Task { @MainActor in
                    guard let self else { return }
                    if let text { self.heard(text) }
                    if finished { self.stop() }
                }
            }
        } catch {
            problem = "Mikrofon se nepodařilo spustit."
            stop()
        }
    }

    /// A new partial result. When the recognizer starts a new sentence after a pause it reports
    /// only the new words; keep the earlier ones instead of replacing them.
    private func heard(_ text: String) {
        let previous = current.trimmingCharacters(in: .whitespaces)
        let new = text.trimmingCharacters(in: .whitespaces)
        if !previous.isEmpty, Self.startedOver(previous: previous, new: new) {
            committed = Self.join(committed, previous)
        }
        current = new
        transcript = Self.join(committed, new)
    }

    /// True when `new` is not a continuation of `previous` and is shorter: the recognizer began
    /// a fresh segment.
    nonisolated static func startedOver(previous: String, new: String) -> Bool {
        let a = previous.lowercased(), b = new.lowercased()
        if b.hasPrefix(a.prefix(max(1, min(a.count, 6)))) { return false }
        // A correction of the same sentence keeps (or grows) its length; a fresh segment starts short.
        return b.count < a.count
    }

    nonisolated static func join(_ a: String, _ b: String) -> String {
        let left = a.trimmingCharacters(in: .whitespaces), right = b.trimmingCharacters(in: .whitespaces)
        if left.isEmpty { return right }
        if right.isEmpty { return left }
        let separator = left.hasSuffix(",") || left.hasSuffix(".") ? " " : ", "
        return left + separator + right
    }

    func stop() {
        guard isListening || request != nil else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Built outside the main actor: the audio engine calls it on its own thread.
    nonisolated private static func feeder(_ request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
    }

    private static func speechAllowed() async -> Bool {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
            }
        default: return false
        }
    }
}

/// "Řekni, co potřebuješ": listens, shows what it heard split into things, adds them all.
struct ShoppingDictationSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var dictation = ShoppingDictation()
    @State private var ai = ShoppingAIParser()

    var body: some View {
        let rules = ShoppingList.parseDictation(dictation.transcript, known: store.shopping)
        // Apple Intelligence's reading once it has caught up with what was said, else the rules.
        let aiReady = ai.items != nil && ai.source == dictation.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        let things = aiReady ? (ai.items ?? rules) : rules
        NavigationStack {
            VStack(spacing: 20) {
                Button {
                    if dictation.isListening { dictation.stop() } else { Task { await dictation.start() } }
                } label: {
                    Image(systemName: dictation.isListening ? "stop.fill" : "mic.fill")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 88, height: 88)
                        .background(Circle().fill(dictation.isListening ? Color.red.gradient : Theme.brand.gradient))
                        .symbolEffect(.pulse, isActive: dictation.isListening)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(dictation.isListening ? "Zastavit diktování" : "Začít diktovat")

                Text(dictation.isListening ? "Poslouchám… třeba „chci koupit tuňáka, rýži a 2 mléka“"
                                           : "Klepni na mikrofon a řekni, co potřebuješ.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)

                if let problem = dictation.problem {
                    Text(problem).font(.footnote).foregroundStyle(Theme.overdue.readable).multilineTextAlignment(.center)
                }

                if ShoppingAIParser.isAvailable && !dictation.transcript.isEmpty {
                    HStack(spacing: 6) {
                        let engineName = ShoppingAIParser.engine == .claude ? "Claude" : "Apple Intelligence"
                        if ai.isWorking {
                            ProgressView().controlSize(.mini)
                            Text("\(engineName) upravuje seznam…")
                        } else if aiReady {
                            Image(systemName: "sparkles")
                            Text("Upraveno pomocí \(engineName)")
                        } else if let problem = ai.problem {
                            Image(systemName: "exclamationmark.triangle")
                            Text(problem)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                }

                if !things.isEmpty {
                    NemoList(background: false) {
                        ForEach(Array(things.enumerated()), id: \.offset) { _, thing in
                            HStack {
                                Text(GroceryCatalog.guess(thing.name).emoji)
                                Text(thing.name.prefix(1).uppercased() + thing.name.dropFirst())
                                Spacer()
                                if !thing.note.isEmpty { Text(thing.note).foregroundStyle(Theme.muted) }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                } else {
                    Spacer()
                }
            }
            .padding(.top, 24)
            .navigationTitle("Nadiktovat nákup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { dictation.stop(); dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Přidat \(things.count)") {
                        dictation.stop()
                        withAnimation { store.addToShopping(things) }
                        dismiss()
                    }
                    .disabled(things.isEmpty || ai.isWorking)
                }
            }
            .task {
                let own = store.shopping.sorted { $0.timesBought > $1.timesBought }.map(\.name)
                dictation.hints = own + GroceryCatalog.entries.map(\.name).filter { !own.contains($0) }
                await dictation.start()
            }
            .onDisappear { dictation.stop() }
            // After a short pause in speaking, let the on-device model tidy the list.
            .task(id: dictation.transcript) {
                guard !dictation.transcript.isEmpty else { return }
                try? await Task.sleep(for: .milliseconds(dictation.isListening ? 900 : 100))
                guard !Task.isCancelled else { return }
                await ai.parse(dictation.transcript, known: store.shopping)
            }
        }
        .presentationDetents([.medium, .large])
    }
}
