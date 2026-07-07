import Foundation
import CoreData
import Observation
import OSLog
import LumaTranslatorCore

public struct TranslationRecordData {
    public let originalText: String
    public let translatedText: String
    public let sourceLanguage: String
    public let targetLanguage: String
    public let modelName: String
    public let provider: String

    public init(
        originalText: String,
        translatedText: String,
        sourceLanguage: String,
        targetLanguage: String,
        modelName: String,
        provider: String
    ) {
        self.originalText = originalText
        self.translatedText = translatedText
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.modelName = modelName
        self.provider = provider
    }
}

@Observable
@MainActor
public final class HistoryStore {
    public var isEnabled = true

    private let container: NSPersistentContainer
    private let saveOperation: (NSManagedObjectContext) throws -> Void
    private var isStoreAvailable = true
    private var context: NSManagedObjectContext { container.viewContext }
    private static let logger = Logger(
        subsystem: "com.lumatranslator.app",
        category: "HistoryStore"
    )

    public convenience init(inMemory: Bool = false, initiallyEnabled: Bool = true) {
        self.init(inMemory: inMemory, initiallyEnabled: initiallyEnabled) { context in
            try context.save()
        }
    }

    internal init(
        inMemory: Bool,
        initiallyEnabled: Bool = true,
        saveOperation: @escaping (NSManagedObjectContext) throws -> Void
    ) {
        self.saveOperation = saveOperation
        isEnabled = initiallyEnabled
        if inMemory {
            container = Self.makeContainer(storeURL: nil)
            do {
                try Self.loadStore(in: container, storeURL: nil)
            } catch {
                Self.logger.error("Failed to load in-memory history store: \(error.localizedDescription)")
                isEnabled = false
                isStoreAvailable = false
            }
        } else {
            let storeURL = Self.applicationSupportURL().appendingPathComponent("Translator.sqlite")
            let result = Self.loadPersistentStore(at: storeURL)
            container = result.container
            isEnabled = result.isEnabled && initiallyEnabled
            isStoreAvailable = result.isStoreAvailable
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    internal init(
        storeURL: URL,
        moveItem: (URL, URL) throws -> Void = {
            try FileManager.default.moveItem(at: $0, to: $1)
        }
    ) {
        saveOperation = { try $0.save() }
        let result = Self.loadPersistentStore(at: storeURL, moveItem: moveItem)
        container = result.container
        isEnabled = result.isEnabled
        isStoreAvailable = result.isStoreAvailable
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    public func save(_ data: TranslationRecordData) throws {
        guard isEnabled, isStoreAvailable else { return }
        let record = NSEntityDescription.insertNewObject(
            forEntityName: "TranslationRecord",
            into: context
        ) as! TranslationRecord
        record.id = UUID()
        record.originalText = data.originalText
        record.translatedText = data.translatedText
        record.sourceLanguage = data.sourceLanguage
        record.targetLanguage = data.targetLanguage
        record.modelName = data.modelName
        record.provider = data.provider
        record.createdAt = Date()
        try persistChanges()
    }

    public func fetchRecent(limit: Int, offset: Int) -> [TranslationRecord] {
        guard isEnabled, isStoreAvailable else { return [] }
        let request = NSFetchRequest<TranslationRecord>(entityName: "TranslationRecord")
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
        request.fetchLimit = limit
        request.fetchOffset = offset
        return (try? context.fetch(request)) ?? []
    }

    public func delete(_ record: TranslationRecord) throws {
        guard isEnabled, isStoreAvailable else { return }
        context.delete(record)
        try persistChanges()
    }

    public func deleteAll() throws {
        guard isStoreAvailable else { return }
        let request = NSFetchRequest<TranslationRecord>(entityName: "TranslationRecord")
        let records = try context.fetch(request)
        for record in records {
            context.delete(record)
        }
        try persistChanges()
    }

    public func totalCount() -> Int {
        guard isEnabled, isStoreAvailable else { return 0 }
        let request = NSFetchRequest<TranslationRecord>(entityName: "TranslationRecord")
        return (try? context.count(for: request)) ?? 0
    }

    public static func initiallyEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: SettingsStore.Keys.saveHistory) as? Bool
            ?? SettingsStore.Defaults.saveHistory
    }

    private func persistChanges() throws {
        do {
            try saveOperation(context)
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func createModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        let entity = NSEntityDescription()
        entity.name = "TranslationRecord"
        entity.managedObjectClassName = NSStringFromClass(TranslationRecord.self)

        let idAttr = NSAttributeDescription()
        idAttr.name = "id"
        idAttr.attributeType = .UUIDAttributeType

        let originalTextAttr = NSAttributeDescription()
        originalTextAttr.name = "originalText"
        originalTextAttr.attributeType = .stringAttributeType

        let translatedTextAttr = NSAttributeDescription()
        translatedTextAttr.name = "translatedText"
        translatedTextAttr.attributeType = .stringAttributeType

        let sourceLanguageAttr = NSAttributeDescription()
        sourceLanguageAttr.name = "sourceLanguage"
        sourceLanguageAttr.attributeType = .stringAttributeType

        let targetLanguageAttr = NSAttributeDescription()
        targetLanguageAttr.name = "targetLanguage"
        targetLanguageAttr.attributeType = .stringAttributeType

        let modelNameAttr = NSAttributeDescription()
        modelNameAttr.name = "modelName"
        modelNameAttr.attributeType = .stringAttributeType

        let providerAttr = NSAttributeDescription()
        providerAttr.name = "provider"
        providerAttr.attributeType = .stringAttributeType

        let createdAtAttr = NSAttributeDescription()
        createdAtAttr.name = "createdAt"
        createdAtAttr.attributeType = .dateAttributeType

        entity.properties = [
            idAttr, originalTextAttr, translatedTextAttr,
            sourceLanguageAttr, targetLanguageAttr,
            modelNameAttr, providerAttr, createdAtAttr,
        ]

        model.entities = [entity]
        return model
    }

    private static func makeContainer(storeURL: URL?) -> NSPersistentContainer {
        let container = NSPersistentContainer(
            name: "Translator",
            managedObjectModel: createModel()
        )
        let description = NSPersistentStoreDescription()
        if let storeURL {
            description.url = storeURL
        } else {
            description.type = NSInMemoryStoreType
        }
        container.persistentStoreDescriptions = [description]
        return container
    }

    private static func loadPersistentStore(
        at storeURL: URL,
        moveItem: (URL, URL) throws -> Void = {
            try FileManager.default.moveItem(at: $0, to: $1)
        }
    ) -> (
        container: NSPersistentContainer,
        isEnabled: Bool,
        isStoreAvailable: Bool
    ) {
        let directory = storeURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        } catch {
            logger.error("Failed to create history directory: \(error.localizedDescription)")
            return disabledInMemoryStore()
        }

        var container = makeContainer(storeURL: storeURL)
        do {
            try loadStore(in: container, storeURL: storeURL)
            return (container, true, true)
        } catch {
            logger.error("Failed to load history store; preserving corrupt files: \(error.localizedDescription)")
        }

        do {
            try backupStoreFiles(at: storeURL, moveItem: moveItem)
        } catch {
            logger.error("Failed to back up corrupt history store: \(error.localizedDescription)")
            return disabledInMemoryStore()
        }

        container = makeContainer(storeURL: storeURL)
        do {
            try loadStore(in: container, storeURL: storeURL)
        } catch {
            logger.error("Failed to rebuild history store: \(error.localizedDescription)")
            return disabledInMemoryStore()
        }
        return (container, true, true)
    }

    private static func loadStore(
        in container: NSPersistentContainer,
        storeURL: URL?
    ) throws {
        let storeType = storeURL == nil ? NSInMemoryStoreType : NSSQLiteStoreType
        let options: [AnyHashable: Any] = [
            NSMigratePersistentStoresAutomaticallyOption: true,
            NSInferMappingModelAutomaticallyOption: true,
        ]
        try container.persistentStoreCoordinator.addPersistentStore(
            ofType: storeType,
            configurationName: nil,
            at: storeURL,
            options: options
        )
    }

    private static func backupStoreFiles(
        at storeURL: URL,
        moveItem: (URL, URL) throws -> Void
    ) throws {
        let timestamp = String(Int(Date().timeIntervalSince1970 * 1_000))
        let identifier = UUID().uuidString
        let fileManager = FileManager.default
        let storeFiles = [
            storeURL,
            URL(fileURLWithPath: storeURL.path + "-wal"),
            URL(fileURLWithPath: storeURL.path + "-shm"),
        ]
        let moves = storeFiles
            .filter { fileManager.fileExists(atPath: $0.path) }
            .map {
                (
                    source: $0,
                    destination: $0.appendingPathExtension("corrupt-\(timestamp)-\(identifier)")
                )
            }
        var completedMoves: [(source: URL, destination: URL)] = []
        do {
            for move in moves {
                try moveItem(move.source, move.destination)
                completedMoves.append(move)
            }
        } catch {
            for move in completedMoves.reversed() {
                do {
                    try moveItem(move.destination, move.source)
                } catch {
                    logger.fault("Failed to roll back history backup: \(error.localizedDescription)")
                }
            }
            throw error
        }
    }

    private static func disabledInMemoryStore() -> (
        container: NSPersistentContainer,
        isEnabled: Bool,
        isStoreAvailable: Bool
    ) {
        let container = makeContainer(storeURL: nil)
        do {
            try loadStore(in: container, storeURL: nil)
            return (container, false, true)
        } catch {
            logger.error("Failed to load fallback history store: \(error.localizedDescription)")
            return (container, false, false)
        }
    }

    private static func applicationSupportURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Translator", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

@objc(TranslationRecord)
public final class TranslationRecord: NSManagedObject {
    @NSManaged public var id: UUID
    @NSManaged public var originalText: String
    @NSManaged public var translatedText: String
    @NSManaged public var sourceLanguage: String
    @NSManaged public var targetLanguage: String
    @NSManaged public var modelName: String
    @NSManaged public var provider: String
    @NSManaged public var createdAt: Date
}
