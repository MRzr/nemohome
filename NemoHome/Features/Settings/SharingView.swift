import SwiftUI
import UIKit
import CloudKit
import NemoCore

/// Settings › Domácnost: invite others through iCloud and see who's in.
struct HouseholdSharingSection: View {
    @Environment(AppStore.self) private var store
    @State private var share: CKShare?
    @State private var presented: SharePresentation?
    @State private var preparing = false
    @State private var error: String?
    @State private var accountStatus: CKAccountStatus?

    var body: some View {
        Section {
            if !store.isCloudEnabled {
                Label("iCloud není pro aplikaci zapnutý, sdílení zatím nejde.", systemImage: "icloud.slash")
                    .foregroundStyle(.secondary)
            } else if let accountStatus, accountStatus != .available {
                Label("V tomto iPhonu není přihlášený iCloud (Nastavení › tvoje jméno › iCloud).", systemImage: "icloud.slash")
                    .foregroundStyle(.secondary)
            } else {
                if let share {
                    ForEach(share.participants, id: \.self) { participant in
                        HStack {
                            Text(name(of: participant))
                            Spacer()
                            Text(status(of: participant)).foregroundStyle(.secondary)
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
            }
            if let error {
                Text(error).font(.footnote).foregroundStyle(Theme.overdue)
            }
        } header: {
            Text("Sdílení přes iCloud")
        } footer: {
            Text(store.isInJoinedHousehold
                 ? "Jsi ve sdílené domácnosti. Úkoly domácnosti, členové a místnosti se synchronizují; návyky a osobní připomínky zůstávají jen tvoje."
                 : "Pozvánku pošleš přes Zprávy, Mail nebo odkaz. Sdílí se úkoly domácnosti, členové a místnosti. Návyky a osobní připomínky zůstávají jen tvoje.")
        }
        .task {
            accountStatus = try? await store.cloudContainer?.accountStatus()
            share = store.existingShare()
        }
        .sheet(item: $presented, onDismiss: { share = store.existingShare() }) { item in
            if let container = store.cloudContainer {
                CloudSharingView(share: item.share, container: container, title: store.household.name)
                    .ignoresSafeArea()
            }
        }
    }

    private var buttonTitle: String {
        if store.isInJoinedHousehold { return "Spravovat členství" }
        return share == nil ? "Pozvat do domácnosti" : "Spravovat pozvané"
    }

    private func open() {
        error = nil
        if let share {
            presented = SharePresentation(share: share)
            return
        }
        preparing = true
        Task {
            do {
                let created = try await store.householdShare()
                share = created
                presented = SharePresentation(share: created)
            } catch {
                self.error = "Pozvánku se nepodařilo připravit: \(error.localizedDescription)"
            }
            preparing = false
        }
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
        case .accepted: return "Připojen(a)"
        case .pending: return "Čeká na přijetí"
        case .removed: return "Odebrán(a)"
        default: return "–"
        }
    }
}

private struct SharePresentation: Identifiable {
    let share: CKShare
    var id: ObjectIdentifier { ObjectIdentifier(share) }
}

/// Apple's iCloud sharing screen: send the invitation, see participants, remove someone, stop sharing.
struct CloudSharingView: UIViewControllerRepresentable {
    @Environment(AppStore.self) private var store
    let share: CKShare
    let container: CKContainer
    let title: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UICloudSharingController {
        share[CKShare.SystemFieldKey.title] = title
        let controller = UICloudSharingController(share: share, container: container)
        controller.modalPresentationStyle = .formSheet
        controller.availablePermissions = [.allowPrivate, .allowReadWrite]
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UICloudSharingController, context: Context) {}

    final class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let parent: CloudSharingView
        init(_ parent: CloudSharingView) { self.parent = parent }

        func itemTitle(for csc: UICloudSharingController) -> String? { parent.title }

        func itemThumbnailData(for csc: UICloudSharingController) -> Data? {
            UIImage(named: "AppIcon")?.pngData()
        }

        func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {}

        func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
            guard let share = csc.share else { return }
            let store = parent.store
            Task { @MainActor in store.persist(share) }
        }

        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
            let share = parent.share
            let store = parent.store
            Task { @MainActor in store.sharingStopped(share) }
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
            List {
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
                    Text("Jsem…")
                } footer: {
                    Text("Podle toho aplikace ví, které úkoly jsou tvoje. Platí jen pro tento iPhone.")
                }
                Section("Nebo jsem nový člen") {
                    TextField("Jméno", text: $newName)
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
