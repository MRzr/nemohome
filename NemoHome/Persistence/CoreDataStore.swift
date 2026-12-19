import CoreData
import CloudKit
import os
import NemoCore

/// The app's database: Core Data in the App Group container, shared with the widgets,
/// mirrored to iCloud by `NSPersistentCloudKitContainer` (since 0.8).
///
/// Two SQLite files:
/// - `NemoHome.sqlite` – the private iCloud database. Holds your habits, personal reminders and
///   settings, and the household you own (which you can share with others).
/// - `NemoHome-shared.sqlite` – the shared iCloud database. Holds a household someone else
///   shared with you, once you accept their invitation.
///
/// Every domain value is one `NemoRecord` row holding the value's JSON (see `StoredRecord`).
/// Household records hang off a "household" root, private ones off the private root; sharing
/// the household root (a `CKShare`) shares exactly the household records.
final class CoreDataStore: @unchecked Sendable {
    static let fileName = "NemoHome.sqlite"
    static let sharedFileName = "NemoHome-shared.sqlite"
    static let cloudContainerID = "iCloud.cz.nemohome.app"

    let container: NSPersistentCloudKitContainer
    let privateStore: NSPersistentStore
    let sharedStore: NSPersistentStore
    /// True when the stores are mirrored to iCloud (only the app; the widget reads locally).
    let isCloudEnabled: Bool

    private init(container: NSPersistentCloudKitContainer, privateStore: NSPersistentStore,
                 sharedStore: NSPersistentStore, isCloudEnabled: Bool) {
        self.container = container
        self.privateStore = privateStore
        self.sharedStore = sharedStore
        self.isCloudEnabled = isCloudEnabled
    }

    /// Opens (or creates) the stores. `cloud` switches on iCloud mirroring (the app only).
    /// Falls back to a local-only database when iCloud can't be set up; returns nil if
    /// even that fails (callers then use the JSON file).
    static func open(at url: URL = storeURL(), inMemory: Bool = false, cloud: Bool = false) -> CoreDataStore? {
        if cloud, canUseCloudKit, let store = load(at: url, inMemory: inMemory, cloud: true) { return store }
        return load(at: url, inMemory: inMemory, cloud: false)
    }

    private static func load(at url: URL, inMemory: Bool, cloud: Bool) -> CoreDataStore? {
        let container = NSPersistentCloudKitContainer(name: "NemoHome", managedObjectModel: model)
        let sharedURL = url.deletingLastPathComponent()
            .appendingPathComponent(url.deletingPathExtension().lastPathComponent + "-shared.sqlite")

        func description(_ url: URL, scope: CKDatabase.Scope) -> NSPersistentStoreDescription {
            let d = NSPersistentStoreDescription(url: inMemory ? URL(fileURLWithPath: "/dev/null") : url)
            d.type = NSSQLiteStoreType
            d.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            d.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            d.shouldMigrateStoreAutomatically = true
            d.shouldInferMappingModelAutomatically = true
            if cloud {
                let options = NSPersistentCloudKitContainerOptions(containerIdentifier: cloudContainerID)
                options.databaseScope = scope
                d.cloudKitContainerOptions = options
            } else {
                d.cloudKitContainerOptions = nil
            }
            return d
        }

        // In memory both stores would share /dev/null, so tests use a second temporary file.
        let privateDescription = description(url, scope: .private)
        let sharedDescription = description(inMemory ? FileManager.default.temporaryDirectory
            .appendingPathComponent("nemo-shared-\(UUID()).sqlite") : sharedURL, scope: .shared)
        container.persistentStoreDescriptions = [privateDescription, sharedDescription]

        var failed = false
        container.loadPersistentStores { _, error in
            if error != nil { failed = true }
        }
        guard !failed,
              let privateStore = container.persistentStoreCoordinator.persistentStore(for: privateDescription.url!),
              let sharedStore = container.persistentStoreCoordinator.persistentStore(for: sharedDescription.url!)
        else {
            for store in container.persistentStoreCoordinator.persistentStores {
                try? container.persistentStoreCoordinator.remove(store)
            }
            return nil
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        return CoreDataStore(container: container, privateStore: privateStore, sharedStore: sharedStore,
                             isCloudEnabled: cloud)
    }

    /// CloudKit traps (crashes, no error) when the app isn't signed with the iCloud entitlement,
    /// so mirroring is only switched on when that's certain enough: never in unit tests (the test
    /// host is unsigned), and on a device only if the provisioning profile names our container.
    static var canUseCloudKit: Bool {
        let env = ProcessInfo.processInfo.environment
        if env["XCTestConfigurationFilePath"] != nil || env["XCTestBundlePath"] != nil
            || NSClassFromString("XCTestCase") != nil { return false }
        #if targetEnvironment(simulator)
        return true
        #else
        // App Store / TestFlight builds have no embedded profile and are signed as configured.
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return true }
        let text = String(decoding: data, as: UTF8.self)
        return text.contains(cloudContainerID) && text.contains("com.apple.developer.icloud-services")
        #endif
    }

    static func storeURL() -> URL {
        NemoStorage.stateURL().deletingLastPathComponent().appendingPathComponent(fileName)
    }

    static var storeExists: Bool { FileManager.default.fileExists(atPath: storeURL().path) }

    // MARK: - Roots

    /// The roots whose records make up what the app shows.
    private struct Roots {
        /// The household in use: the one shared with you if you joined one, otherwise your own.
        var household: [NSManagedObject]
        var privateRoots: [NSManagedObject]
        var joined: Bool

        var all: [NSManagedObject] { household + privateRoots }
    }

    private func roots(in context: NSManagedObjectContext, create: Bool) throws -> Roots {
        func fetch(shared: Bool, store: NSPersistentStore) throws -> [NSManagedObject] {
            let request = NSFetchRequest<NSManagedObject>(entityName: "NemoRoot")
            request.predicate = NSPredicate(format: "isShared == %@", NSNumber(value: shared))
            request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
            request.affectedStores = [store]
            return try context.fetch(request)
        }
        func make(shared: Bool) -> NSManagedObject {
            let root = NSEntityDescription.insertNewObject(forEntityName: "NemoRoot", into: context)
            root.setValue(UUID(), forKey: "id")
            root.setValue(shared, forKey: "isShared")
            root.setValue(Date(), forKey: "createdAt")
            context.assign(root, to: privateStore)
            return root
        }

        let joined = try fetch(shared: true, store: sharedStore)
        var own = try fetch(shared: true, store: privateStore)
        var privateRoots = try fetch(shared: false, store: privateStore)
        if create && joined.isEmpty && own.isEmpty { own = [make(shared: true)] }
        if create && privateRoots.isEmpty { privateRoots = [make(shared: false)] }
        // Only the oldest root of each kind counts. A reinstalled app starts with fresh roots and
        // the real ones arrive from iCloud later; the older (real) ones then take over again.
        return Roots(household: Array((joined.isEmpty ? own : joined).prefix(1)),
                     privateRoots: Array(privateRoots.prefix(1)), joined: !joined.isEmpty)
    }

    /// The root of the household in use, from the main context (for sharing).
    func householdRoot() -> NSManagedObject? {
        let context = container.viewContext
        var result: NSManagedObject?
        context.performAndWait {
            if let roots = try? roots(in: context, create: true) {
                if context.hasChanges { try? context.save() }
                result = roots.household.first
            }
        }
        return result
    }

    /// True once you accepted someone else's household.
    var hasJoinedHousehold: Bool {
        let context = container.newBackgroundContext()
        var joined = false
        context.performAndWait { joined = (try? roots(in: context, create: false).joined) ?? false }
        return joined
    }

    // MARK: - Reading

    /// Every record in use, freshly read from disk (picks up writes from the widget and iCloud).
    func loadRecords() throws -> [StoredRecord] {
        let context = container.newBackgroundContext()
        var result: [StoredRecord] = []
        var thrown: Error?
        context.performAndWait {
            do {
                let roots = try roots(in: context, create: false)
                let request = NSFetchRequest<NSManagedObject>(entityName: "NemoRecord")
                request.returnsObjectsAsFaults = false
                // Records of the household in use and your private records. A household you
                // had before joining another one stays in the database, just not shown.
                request.predicate = NSPredicate(format: "root IN %@", roots.all)
                let rows = try context.fetch(request)
                // CloudKit can deliver the same record twice; the newest copy wins.
                var newest: [String: (Date, StoredRecord)] = [:]
                for row in rows {
                    guard let record = Self.record(from: row) else { continue }
                    let updated = row.value(forKey: "updatedAt") as? Date ?? .distantPast
                    if let existing = newest[record.key], existing.0 >= updated { continue }
                    newest[record.key] = (updated, record)
                }
                result = newest.values.map(\.1)
            } catch {
                thrown = error
            }
        }
        if let thrown { throw thrown }
        return result
    }

    func loadState() -> NemoState? {
        guard let records = try? loadRecords() else { return nil }
        return RecordCodec.state(from: records)?.state
    }

    // MARK: - Writing

    /// Writes only what changed between `old` and `new`.
    func apply(_ changes: RecordChanges) throws {
        guard !changes.isEmpty else { return }
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        var thrown: Error?
        context.performAndWait {
            do {
                let roots = try roots(in: context, create: true)
                guard let householdRoot = roots.household.first, let privateRoot = roots.privateRoots.first else { return }
                let ids = (changes.upserts + changes.deletions).map(\.id)
                let request = NSFetchRequest<NSManagedObject>(entityName: "NemoRecord")
                request.predicate = NSPredicate(format: "id IN %@ AND root IN %@", ids, roots.all)
                var existing: [String: [NSManagedObject]] = [:]
                for row in try context.fetch(request) {
                    guard let id = row.value(forKey: "id") as? UUID, let kind = row.value(forKey: "kind") as? String else { continue }
                    existing["\(kind)/\(id.uuidString)", default: []].append(row)
                }
                let now = Date()

                for record in changes.upserts {
                    let root = record.isShared ? householdRoot : privateRoot
                    let targetStore = root.objectID.persistentStore ?? privateStore
                    var rows = existing[record.key] ?? []
                    // A row can't move between the private and the shared database: a value that
                    // changed sides (a personal reminder that became shared) is written anew.
                    let wrongStore = rows.filter { $0.objectID.persistentStore != targetStore }
                    for row in wrongStore { context.delete(row) }
                    rows.removeAll { $0.objectID.persistentStore != targetStore }

                    let row: NSManagedObject
                    if let first = rows.first {
                        row = first
                    } else {
                        row = NSEntityDescription.insertNewObject(forEntityName: "NemoRecord", into: context)
                        context.assign(row, to: targetStore)
                    }
                    for duplicate in rows.dropFirst() { context.delete(duplicate) }
                    row.setValue(record.id, forKey: "id")
                    row.setValue(record.kind.rawValue, forKey: "kind")
                    row.setValue(record.payload, forKey: "payload")
                    row.setValue(now, forKey: "updatedAt")
                    row.setValue(root, forKey: "root")
                }
                for record in changes.deletions {
                    for row in existing[record.key] ?? [] { context.delete(row) }
                }
                if context.hasChanges { try context.save() }
            } catch {
                thrown = error
            }
        }
        if let thrown { throw thrown }
    }

    /// Replaces everything with `records` (first import).
    func replaceAll(with records: [StoredRecord]) throws {
        let current = (try? loadRecords()) ?? []
        try apply(RecordCodec.changes(from: current, to: records))
    }

    // MARK: - Sharing the household (iCloud)

    /// Nil without iCloud: creating a CKContainer without the entitlement crashes.
    var cloudContainer: CKContainer? { isCloudEnabled ? CKContainer(identifier: Self.cloudContainerID) : nil }

    /// The invitation of the household in use, if it is shared already.
    func existingShare() -> CKShare? {
        guard isCloudEnabled, let root = householdRoot() else { return nil }
        if let share = try? container.fetchShares(matching: [root.objectID])[root.objectID] { return share }
        // A household shared with you: the share lives in the shared database.
        return (try? container.fetchShares(in: sharedStore))?.first
    }

    /// Runs an iCloud step but gives up after `seconds`, so the screen never spins forever.
    static func withTimeout<T: Sendable>(_ seconds: Double, _ step: String,
                                         _ work: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await work() }
            group.addTask {
                try await Task.sleep(for: .seconds(seconds))
                throw SharingError.timedOut(step)
            }
            defer { group.cancelAll() }
            do {
                let result = try await group.next()!
                return result
            } catch {
                sharingLog.error("\(step, privacy: .public) failed: \(String(describing: error), privacy: .public)")
                throw error
            }
        }
    }

    /// Creates the invitation for your household (or returns the existing one).
    func shareHousehold(title: String) async throws -> CKShare {
        let container = UncheckedBox(self)
        return try await Self.withTimeout(30, "Vytvoření pozvánky") { try await container.value.createShare(title: title) }
    }

    private func createShare(title: String) async throws -> CKShare {
        if let share = existingShare() { return share }
        guard isCloudEnabled, let root = householdRoot() else { throw SharingError.iCloudOff }
        let (_, share, _) = try await container.share([root], to: nil)
        share[CKShare.SystemFieldKey.title] = title
        try await container.persistUpdatedShare(share, in: privateStore)
        return share
    }

    /// Accepts an invitation someone sent you (opened from Messages, Mail…).
    func accept(_ metadata: CKShare.Metadata) async throws {
        guard isCloudEnabled else { throw SharingError.iCloudOff }
        _ = try await container.acceptShareInvitations(from: [metadata], into: sharedStore)
    }

    /// Saves a share changed in the iCloud sharing screen (participants, permissions).
    func persist(_ share: CKShare) {
        let store = isOwner(of: share) ? privateStore : sharedStore
        container.persistUpdatedShare(share, in: store, completion: { _, _ in })
    }

    /// An invitation link anyone can open (for when sending through Apple's screen fails,
    /// e.g. the other person's iCloud can't be found by phone number).
    func invitationLink(title: String) async throws -> URL {
        let share = try await shareHousehold(title: title)
        if share.publicPermission == .none {
            share.publicPermission = .readWrite
            let box = UncheckedBox((container, share, privateStore))
            _ = try await Self.withTimeout(30, "Uložení odkazu") {
                try await box.value.0.persistUpdatedShare(box.value.1, in: box.value.2)
            }
        }
        guard let url = share.url else { throw SharingError.noLink }
        return url
    }

    /// Readable Czech text for what iCloud answered.
    static func explain(_ error: Error) -> String {
        sharingLog.error("sharing error: \(String(describing: error), privacy: .public)")
        guard let ck = error as? CKError else { return error.localizedDescription }
        switch ck.code {
        case .notAuthenticated: return "V iPhonu není přihlášený iCloud."
        case .networkUnavailable, .networkFailure: return "Není připojení k internetu."
        case .quotaExceeded: return "Na iCloudu došlo místo."
        case .badContainer, .missingEntitlement, .permissionFailure:
            return "Aplikace nemá přístup ke svému iCloud kontejneru (chyba \(ck.code.rawValue))."
        case .serverRejectedRequest, .invalidArguments, .unknownItem:
            return "iCloud pozvánku odmítl – nejspíš ještě není nasazené schéma databáze v produkci (chyba \(ck.code.rawValue))."
        default: return "\(ck.localizedDescription) (chyba \(ck.code.rawValue))"
        }
    }

    func isOwner(of share: CKShare) -> Bool {
        share.currentUserParticipant?.role == .owner || share.owner.userIdentity.userRecordID?.recordName == CKCurrentUserDefaultName
    }

    /// You left a household someone shared with you: its copy is removed from this iPhone
    /// (the owner and the others keep everything). Your own household shows again.
    func leaveJoinedHousehold(_ share: CKShare) {
        guard !isOwner(of: share) else { return }
        container.purgeObjectsAndRecordsInZone(with: share.recordID.zoneID, in: sharedStore, completion: { _, _ in })
    }

    enum SharingError: LocalizedError {
        case iCloudOff, noLink, timedOut(String)
        var errorDescription: String? {
            switch self {
            case .timedOut(let step): "\(step): iCloud neodpověděl do 30 sekund. Zkontroluj připojení; pokud to trvá, iCloud databáze aplikace ještě není připravená v produkci."
            case .iCloudOff: "iCloud není v tomto iPhonu zapnutý nebo aplikace nemá iCloud oprávnění."
            case .noLink: "iCloud zatím nevrátil odkaz na pozvánku. Zkus to za chvilku znovu."
            }
        }
    }

    private static func record(from row: NSManagedObject) -> StoredRecord? {
        guard let id = row.value(forKey: "id") as? UUID,
              let kindName = row.value(forKey: "kind") as? String,
              let kind = StoredRecord.Kind(rawValue: kindName),
              let payload = row.value(forKey: "payload") as? Data else { return nil }
        let isShared = (row.value(forKey: "root") as? NSManagedObject)?.value(forKey: "isShared") as? Bool ?? false
        return StoredRecord(id: id, kind: kind, isShared: isShared, payload: payload)
    }

    // MARK: - Model (in code, so there is no .xcdatamodeld to keep in sync)

    static let model: NSManagedObjectModel = {
        func attribute(_ name: String, _ type: NSAttributeType, defaultValue: Any? = nil) -> NSAttributeDescription {
            let a = NSAttributeDescription()
            a.name = name
            a.attributeType = type
            a.isOptional = true
            a.defaultValue = defaultValue
            return a
        }

        let root = NSEntityDescription()
        root.name = "NemoRoot"
        root.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

        let record = NSEntityDescription()
        record.name = "NemoRecord"
        record.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

        let records = NSRelationshipDescription()
        records.name = "records"
        records.destinationEntity = record
        records.minCount = 0
        records.maxCount = 0
        records.isOptional = true
        records.deleteRule = .cascadeDeleteRule

        let rootLink = NSRelationshipDescription()
        rootLink.name = "root"
        rootLink.destinationEntity = root
        rootLink.minCount = 0
        rootLink.maxCount = 1
        rootLink.isOptional = true
        rootLink.deleteRule = .nullifyDeleteRule

        records.inverseRelationship = rootLink
        rootLink.inverseRelationship = records

        root.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("isShared", .booleanAttributeType, defaultValue: false),
            attribute("createdAt", .dateAttributeType),
            records,
        ]

        let payload = attribute("payload", .binaryDataAttributeType)
        payload.allowsExternalBinaryDataStorage = true
        record.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("kind", .stringAttributeType),
            payload,
            attribute("updatedAt", .dateAttributeType),
            rootLink,
        ]

        let model = NSManagedObjectModel()
        model.entities = [root, record]
        return model
    }()
}

let sharingLog = Logger(subsystem: "cz.nemohome.app", category: "sharing")

/// Carries a non-Sendable value into a timed task (used only from the main actor flow).
struct UncheckedBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}
