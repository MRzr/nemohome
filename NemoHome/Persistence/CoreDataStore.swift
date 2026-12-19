import CoreData
import NemoCore

/// The app's database: Core Data in the App Group container, shared with the widgets.
///
/// Built on `NSPersistentCloudKitContainer` and modelled the way CloudKit needs it
/// (every attribute optional, no unique constraints, every relationship with an
/// inverse), so Phase 4 only switches on iCloud sync and sharing.
///
/// Every domain value is one `NemoRecord` row holding the value's JSON (see `StoredRecord`).
/// Household records hang off the shared root, private ones (habits, personal reminders,
/// settings) off the private root: sharing the household later shares exactly those.
final class CoreDataStore: @unchecked Sendable {
    static let fileName = "NemoHome.sqlite"

    let container: NSPersistentCloudKitContainer

    private init(container: NSPersistentCloudKitContainer) {
        self.container = container
    }

    /// Opens (or creates) the store. Returns nil if it can't be opened; callers fall back to JSON.
    static func open(at url: URL = storeURL(), inMemory: Bool = false) -> CoreDataStore? {
        let container = NSPersistentCloudKitContainer(name: "NemoHome", managedObjectModel: model)
        let description = NSPersistentStoreDescription(url: inMemory ? URL(fileURLWithPath: "/dev/null") : url)
        description.type = NSSQLiteStoreType
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        // Phase 4 sets CloudKit options here (iCloud.cz.nemohome.app). Until then the store is local.
        description.cloudKitContainerOptions = nil
        container.persistentStoreDescriptions = [description]

        var failed = false
        container.loadPersistentStores { _, error in
            if error != nil { failed = true }
        }
        guard !failed else { return nil }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        return CoreDataStore(container: container)
    }

    static func storeURL() -> URL {
        NemoStorage.stateURL().deletingLastPathComponent().appendingPathComponent(fileName)
    }

    static var storeExists: Bool { FileManager.default.fileExists(atPath: storeURL().path) }

    // MARK: - Reading

    /// Every record, freshly read from disk (picks up writes from the widget or, later, iCloud).
    func loadRecords() throws -> [StoredRecord] {
        let context = container.newBackgroundContext()
        var result: [StoredRecord] = []
        var thrown: Error?
        context.performAndWait {
            do {
                let request = NSFetchRequest<NSManagedObject>(entityName: "NemoRecord")
                request.returnsObjectsAsFaults = false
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
                let ids = (changes.upserts + changes.deletions).map(\.id)
                let request = NSFetchRequest<NSManagedObject>(entityName: "NemoRecord")
                request.predicate = NSPredicate(format: "id IN %@", ids)
                var existing: [String: [NSManagedObject]] = [:]
                for row in try context.fetch(request) {
                    guard let id = row.value(forKey: "id") as? UUID, let kind = row.value(forKey: "kind") as? String else { continue }
                    existing["\(kind)/\(id.uuidString)", default: []].append(row)
                }
                let sharedRoot = try root(shared: true, in: context)
                let privateRoot = try root(shared: false, in: context)
                let now = Date()

                for record in changes.upserts {
                    let rows = existing[record.key] ?? []
                    let row = rows.first ?? NSEntityDescription.insertNewObject(forEntityName: "NemoRecord", into: context)
                    for duplicate in rows.dropFirst() { context.delete(duplicate) }
                    row.setValue(record.id, forKey: "id")
                    row.setValue(record.kind.rawValue, forKey: "kind")
                    row.setValue(record.payload, forKey: "payload")
                    row.setValue(now, forKey: "updatedAt")
                    row.setValue(record.isShared ? sharedRoot : privateRoot, forKey: "root")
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

    private func root(shared: Bool, in context: NSManagedObjectContext) throws -> NSManagedObject {
        let request = NSFetchRequest<NSManagedObject>(entityName: "NemoRoot")
        request.predicate = NSPredicate(format: "isShared == %@", NSNumber(value: shared))
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
        if let found = try context.fetch(request).first { return found }
        let root = NSEntityDescription.insertNewObject(forEntityName: "NemoRoot", into: context)
        root.setValue(UUID(), forKey: "id")
        root.setValue(shared, forKey: "isShared")
        root.setValue(Date(), forKey: "createdAt")
        return root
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
