import SwiftUI
import UIKit
import CloudKit
import NemoCore

/// Settings › Domácnost: invite others through iCloud and see who's in.
struct HouseholdSharingSection: View {
    @Environment(AppStore.self) private var store
    @State private var share: CKShare?
    @State private var preparing = false
    @State private var error: String?
    @State private var accountStatus: CKAccountStatus?

    var body: some View {
        Section {
            if !store.isCloudEnabled {
                Label("iCloud není pro aplikaci zapnutý, sdílení zatím nejde.", systemImage: "icloud.slash")
                    .foregroundStyle(Theme.muted)
            } else if let accountStatus, accountStatus != .available {
                Label("V tomto iPhonu není přihlášený iCloud (Nastavení › tvoje jméno › iCloud).", systemImage: "icloud.slash")
                    .foregroundStyle(Theme.muted)
            } else {
                if let share {
                    ForEach(share.participants, id: \.self) { participant in
                        HStack {
                            Text(name(of: participant))
                            Spacer()
                            Text(status(of: participant)).foregroundStyle(Theme.muted)
                        }
                    }
                }
                Button {
                    open()
                } label: {
                    HStack {
                        Label(buttonTitle, systemImage: store.isInJoinedHousehold ? "person.2" : "person.badge.plus")
                        if preparing { Spacer(); ProgressView() }
                    }
                }
                .disabled(preparing)
                if !store.isInJoinedHousehold {
                    Button {
                        sendLink()
                    } label: {
                        Label("Poslat odkaz (Zprávy, WhatsApp…)", systemImage: "link")
                    }
                    .disabled(preparing)
                }
            }
            if let error {
                Text(error).font(.footnote).foregroundStyle(Theme.overdue.readable)
            }
        } header: {
            Text("Sdílení přes iCloud").foregroundStyle(Theme.muted)
        } footer: {
            Text(store.isInJoinedHousehold
                 ? "Jsi ve sdílené domácnosti. Úkoly domácnosti, členové a místnosti se synchronizují; návyky a osobní připomínky zůstávají jen tvoje."
                 : "Pozvánku pošleš přes Zprávy, Mail nebo odkaz. Kdo dostane odkaz, může se připojit. Sdílí se úkoly domácnosti, členové a místnosti. Návyky a osobní připomínky zůstávají jen tvoje.").foregroundStyle(Theme.muted)
        }
        .task {
            accountStatus = try? await store.cloudContainer?.accountStatus()
            share = store.existingShare()
        }
    }

    private var buttonTitle: String {
        if store.isInJoinedHousehold { return "Spravovat členství" }
        return share == nil ? "Pozvat do domácnosti" : "Spravovat pozvané"
    }

    private func open() {
        error = nil
        if let share {
            present(share)
            return
        }
        preparing = true
        Task {
            do {
                let created = try await store.householdShare()
                share = created
                present(created)
            } catch {
                self.error = "Pozvánku se nepodařilo připravit: \(CoreDataStore.explain(error))"
            }
            preparing = false
        }
    }

    /// Plain link through the normal share sheet: works in any app, also when Apple's
    /// invitation screen can't find the other person's iCloud.
    private func sendLink() {
        error = nil
        preparing = true
        Task {
            do {
                let url = try await store.invitationLink()
                share = store.existingShare()
                UIPasteboard.general.url = url
                let text = "Pojď do naší domácnosti v NEMO home 🐠 \(url.absoluteString)"
                if !CloudSharingPresenter.presentActivity(items: [text]) {
                    error = "Odkaz je zkopírovaný, vlož ho do zprávy."
                }
            } catch {
                self.error = "Odkaz se nepodařilo připravit: \(CoreDataStore.explain(error))"
            }
            preparing = false
        }
    }

    /// Apple's sharing screen must be presented by UIKit itself: wrapped in a SwiftUI sheet
    /// (inside the Settings sheet) it opened empty or closed straight away.
    private func present(_ share: CKShare) {
        guard let container = store.cloudContainer else {
            error = CoreDataStore.SharingError.iCloudOff.localizedDescription
            return
        }
        let presented = CloudSharingPresenter.present(share: share, container: container, title: store.household.name,
                                                      store: store) {
            self.share = store.existingShare()
        }
        if !presented { error = "Okno sdílení se nepodařilo otevřít. Zkus to prosím znovu." }
    }

    private func name(of participant: CKShare.Participant) -> String {
        if let components = participant.userIdentity.nameComponents {
            let formatted = PersonNameComponentsFormatter.localizedString(from: components, style: .default)
            if !formatted.isEmpty { return formatted }
        }
        return participant.userIdentity.lookupInfo?.emailAddress
            ?? participant.userIdentity.lookupInfo?.phoneNumber ?? "Pozvaný člen"
    }

    private func status(of participant: CKShare.Participant) -> String {
        if participant.role == .owner { return "Správce" }
        switch participant.acceptanceStatus {
        case .accepted: return "Připojeno"
        case .pending: return "Čeká na přijetí"
        case .removed: return "Odebráno"
        default: return "–"
        }
    }
}

/// Presents Apple's iCloud sharing screen (send the invitation, see participants, remove
/// someone, stop sharing) on top of whatever is on screen.
@MainActor
enum CloudSharingPresenter {
    /// Keeps the delegate alive while the screen is open (UIKit holds it weakly).
    private static var current: Delegate?

    @discardableResult
    static func present(share: CKShare, container: CKContainer, title: String, store: AppStore,
                        onClose: @escaping () -> Void) -> Bool {
        guard let top = topViewController() else { return false }
        share[CKShare.SystemFieldKey.title] = title
        let controller = UICloudSharingController(share: share, container: container)
        // "Kdo má přístup": only invited people, or anyone with the link.
        controller.availablePermissions = [.allowPrivate, .allowPublic, .allowReadWrite]
        let delegate = Delegate(share: share, title: title, store: store, onClose: onClose)
        current = delegate
        controller.delegate = delegate
        // iPad needs an anchor; on iPhone this is ignored.
        controller.popoverPresentationController?.sourceView = top.view
        controller.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY,
                                                                     width: 1, height: 1)
        top.present(controller, animated: true)
        return true
    }

    /// The ordinary share sheet (Zprávy, WhatsApp, Mail, Kopírovat).
    static func presentActivity(items: [Any]) -> Bool {
        guard let top = topViewController() else { return false }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.popoverPresentationController?.sourceView = top.view
        controller.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY,
                                                                     width: 1, height: 1)
        top.present(controller, animated: true)
        return true
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow } ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }

    final class Delegate: NSObject, UICloudSharingControllerDelegate {
        let share: CKShare
        let title: String
        let store: AppStore
        let onClose: () -> Void

        init(share: CKShare, title: String, store: AppStore, onClose: @escaping () -> Void) {
            self.share = share
            self.title = title
            self.store = store
            self.onClose = onClose
        }

        func itemTitle(for csc: UICloudSharingController) -> String? { title }

        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
            let store = store
            Task { @MainActor in store.sharingFailed(error) }
        }

        func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
            guard let share = csc.share else { return }
            let store = store, onClose = onClose
            Task { @MainActor in
                store.persist(share)
                onClose()
            }
        }

        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
            let store = store, share = share, onClose = onClose
            Task { @MainActor in
                store.sharingStopped(share)
                onClose()
            }
        }
    }
}

/// "Kdo jsi?" – after joining a household this iPhone picks its member (or adds a new one).
struct WhoAmIView: View {
    @Environment(AppStore.self) private var store
    @State private var newName = ""
    @State private var emoji = "🐳"

    var body: some View {
        NavigationStack {
            NemoList {
                Section {
                    ForEach(store.activeMembers) { member in
                        Button {
                            store.chooseMe(member.id)
                        } label: {
                            HStack {
                                MemberAvatar(member: member, size: 30)
                                Text(member.displayName).foregroundStyle(.primary)
                            }
                        }
                    }
                } header: {
                    Text("Jsem…").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Podle toho aplikace ví, které úkoly jsou tvoje. Platí jen pro tento iPhone.").foregroundStyle(Theme.muted)
                }
                NemoSection("Nebo jsem nový člen") {
                    TextField("Jméno", text: $newName, prompt: Theme.hint("Jméno"))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                        ForEach(ProfileEditView.emojis, id: \.self) { e in
                            Text(e).font(.title)
                                .frame(width: 44, height: 44)
                                .background(emoji == e ? Theme.brand.opacity(0.2) : .clear, in: Circle())
                                .onTapGesture { emoji = e }
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                    Button("Přidat mě") {
                        store.joinAsNewMember(name: newName.trimmingCharacters(in: .whitespaces), emoji: emoji,
                                              colorHex: "#60A5FA")
                    }
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .navigationTitle("Kdo jsi?")
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
    }
}
