import UIKit
import SwiftUI
import UniformTypeIdentifiers
import NemoCore

/// Sdílet › NEMO home: takes a shopping list shared as text (Cookidoo, Notes, Messages, a .txt
/// file), keeps it in the App Group and tells you to open NEMO, where you confirm the items.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: ShareView(model: model) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await collect() }
    }

    private func collect() async {
        var texts: [String] = []
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        for item in items {
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                   let loaded = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) {
                    if let string = loaded as? String { texts.append(string) }
                    else if let url = loaded as? URL, let string = try? String(contentsOf: url, encoding: .utf8) { texts.append(string) }
                    else if let data = loaded as? Data, let string = String(data: data, encoding: .utf8) { texts.append(string) }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier),
                          let url = try? await provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) as? URL,
                          let string = try? String(contentsOf: url, encoding: .utf8) {
                    texts.append(string)
                }
            }
            if texts.isEmpty, let string = item.attributedContentText?.string, !string.isEmpty { texts.append(string) }
        }
        let text = texts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        let count = ShoppingImport.parse(text).count
        if count > 0 { NemoStorage.queueShoppingImport(text) }
        await MainActor.run { model.count = count; model.done = true }
    }
}

@MainActor
final class ShareModel: ObservableObject {
    @Published var count = 0
    @Published var done = false
}

private struct ShareView: View {
    @ObservedObject var model: ShareModel
    let close: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("🐠").font(.system(size: 56))
            if !model.done {
                ProgressView()
            } else if model.count > 0 {
                Text("Nákup je připravený").font(.title2.bold())
                Text("Našel jsem \(model.count) položek. Otevři NEMO home, v Nákupu je potvrdíš.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            } else {
                Text("Žádné položky").font(.title2.bold())
                Text("V tomhle textu jsem nákupní seznam nenašel.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            Button(action: close) {
                Text("Hotovo").bold().frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 1.0, green: 0.48, blue: 0.29))
            .disabled(!model.done)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .fontDesign(.rounded)
    }
}
