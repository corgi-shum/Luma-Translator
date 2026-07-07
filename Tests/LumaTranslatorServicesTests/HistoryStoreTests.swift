import XCTest
import CoreData
@testable import LumaTranslatorServices
import LumaTranslatorCore

@MainActor
final class HistoryStoreTests: XCTestCase {
    private lazy var sut = HistoryStore(inMemory: true)

    func testSaveAndFetchRecord() throws {
        try sut.save(
            TranslationRecordData(
                originalText: "Hello",
                translatedText: "你好",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            ))
        let records = sut.fetchRecent(limit: 10, offset: 0)
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.originalText, "Hello")
        XCTAssertEqual(records.first?.translatedText, "你好")
    }

    func testFetchRespectsLimit() throws {
        for i in 0..<5 {
            try sut.save(
                TranslationRecordData(
                    originalText: "Text \(i)",
                    translatedText: "译文 \(i)",
                    sourceLanguage: "English",
                    targetLanguage: "Chinese",
                    modelName: "gpt-4",
                    provider: "OpenAI"
                ))
        }
        let records = sut.fetchRecent(limit: 3, offset: 0)
        XCTAssertEqual(records.count, 3)
    }

    func testFetchRespectsOffset() throws {
        for i in 0..<5 {
            try sut.save(
                TranslationRecordData(
                    originalText: "Text \(i)",
                    translatedText: "译文 \(i)",
                    sourceLanguage: "English",
                    targetLanguage: "Chinese",
                    modelName: "gpt-4",
                    provider: "OpenAI"
                ))
        }
        let page2 = sut.fetchRecent(limit: 3, offset: 3)
        XCTAssertEqual(page2.count, 2)
    }

    func testDeleteSingleRecord() throws {
        try sut.save(
            TranslationRecordData(
                originalText: "Delete me",
                translatedText: "删除",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            ))
        var records = sut.fetchRecent(limit: 10, offset: 0)
        XCTAssertEqual(records.count, 1)
        try sut.delete(records[0])
        records = sut.fetchRecent(limit: 10, offset: 0)
        XCTAssertTrue(records.isEmpty)
    }

    func testDeleteAll() throws {
        for i in 0..<3 {
            try sut.save(
                TranslationRecordData(
                    originalText: "Text \(i)",
                    translatedText: "译文 \(i)",
                    sourceLanguage: "English",
                    targetLanguage: "Chinese",
                    modelName: "gpt-4",
                    provider: "OpenAI"
                ))
        }
        try sut.deleteAll()
        let records = sut.fetchRecent(limit: 10, offset: 0)
        XCTAssertTrue(records.isEmpty)
    }

    func testSaveIsNoOpWhenDisabled() throws {
        sut.isEnabled = false
        try sut.save(
            TranslationRecordData(
                originalText: "No save",
                translatedText: "不保存",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            ))
        let records = sut.fetchRecent(limit: 10, offset: 0)
        XCTAssertTrue(records.isEmpty)
    }

    func testDeleteAllStillClearsHistoryWhenSavingIsDisabled() throws {
        try sut.save(
            TranslationRecordData(
                originalText: "Private",
                translatedText: "隐私",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            )
        )

        sut.isEnabled = false
        try sut.deleteAll()
        sut.isEnabled = true

        XCTAssertEqual(sut.totalCount(), 0)
    }

    func testInitialEnabledStateUsesStoredValueOrPrivacyDefault() {
        let suiteName = UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertFalse(HistoryStore.initiallyEnabled(defaults: defaults))
        defaults.set(true, forKey: SettingsStore.Keys.saveHistory)
        XCTAssertTrue(HistoryStore.initiallyEnabled(defaults: defaults))
        defaults.set(false, forKey: SettingsStore.Keys.saveHistory)
        XCTAssertFalse(HistoryStore.initiallyEnabled(defaults: defaults))
    }

    func testFailedSaveRollsBackPendingRecordBeforeNextSuccess() throws {
        var attempts = 0
        let store = HistoryStore(inMemory: true) { context in
            attempts += 1
            if attempts == 1 { throw CocoaError(.validationMissingMandatoryProperty) }
            try context.save()
        }

        XCTAssertThrowsError(try store.save(makeRecordData(original: "First")))
        try store.save(makeRecordData(original: "Second"))

        XCTAssertEqual(store.fetchRecent(limit: 10, offset: 0).map(\.originalText), ["Second"])
    }

    func testFailedDeleteRollsBackAndRecordCanBeDeletedLater() throws {
        var shouldFail = false
        let store = HistoryStore(inMemory: true) { context in
            if shouldFail { throw CocoaError(.validationMissingMandatoryProperty) }
            try context.save()
        }
        try store.save(makeRecordData(original: "Keep"))
        let record = try XCTUnwrap(store.fetchRecent(limit: 1, offset: 0).first)

        shouldFail = true
        XCTAssertThrowsError(try store.delete(record))
        XCTAssertEqual(store.fetchRecent(limit: 10, offset: 0).map(\.originalText), ["Keep"])

        shouldFail = false
        try store.delete(record)
        XCTAssertEqual(store.totalCount(), 0)
    }

    func testFailedDeleteAllRollsBackAllRecordsAndCanSucceedLater() throws {
        var shouldFail = false
        let store = HistoryStore(inMemory: true) { context in
            if shouldFail { throw CocoaError(.validationMissingMandatoryProperty) }
            try context.save()
        }
        try store.save(makeRecordData(original: "First"))
        try store.save(makeRecordData(original: "Second"))

        shouldFail = true
        XCTAssertThrowsError(try store.deleteAll())
        XCTAssertEqual(
            Set(store.fetchRecent(limit: 10, offset: 0).map(\.originalText)),
            Set(["First", "Second"])
        )

        shouldFail = false
        try store.deleteAll()
        XCTAssertEqual(store.totalCount(), 0)
    }

    private func makeRecordData(original: String) -> TranslationRecordData {
        TranslationRecordData(
            originalText: original,
            translatedText: "Translated",
            sourceLanguage: "English",
            targetLanguage: "Chinese",
            modelName: "gpt-4",
            provider: "OpenAI"
        )
    }

    func testRecordsOrderedByCreatedAtDescending() throws {
        try sut.save(
            TranslationRecordData(
                originalText: "First",
                translatedText: "第一",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            ))
        try sut.save(
            TranslationRecordData(
                originalText: "Second",
                translatedText: "第二",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            ))
        let records = sut.fetchRecent(limit: 10, offset: 0)
        XCTAssertEqual(records.first?.originalText, "Second")
    }

    func testCorruptPersistentStoreIsBackedUpAndRebuilt() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let storeURL = directory.appendingPathComponent("Translator.sqlite")
        let storeFiles = [
            storeURL,
            URL(fileURLWithPath: storeURL.path + "-wal"),
            URL(fileURLWithPath: storeURL.path + "-shm"),
        ]
        for fileURL in storeFiles {
            try Data("not a sqlite database".utf8).write(to: fileURL)
        }

        let recoveredStore = HistoryStore(storeURL: storeURL)

        XCTAssertTrue(recoveredStore.isEnabled)
        XCTAssertEqual(recoveredStore.totalCount(), 0)
        try recoveredStore.save(
            TranslationRecordData(
                originalText: "Recovered",
                translatedText: "已恢复",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            )
        )
        let recoveredRecords = recoveredStore.fetchRecent(limit: 10, offset: 0)
        XCTAssertEqual(recoveredRecords.count, 1)
        XCTAssertEqual(recoveredRecords.first?.originalText, "Recovered")
        let directoryContents = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )
        for fileURL in storeFiles {
            XCTAssertTrue(
                directoryContents.contains {
                    $0.lastPathComponent.hasPrefix(fileURL.lastPathComponent + ".corrupt-")
                },
                "Expected a backup for \(fileURL.lastPathComponent)"
            )
        }
    }

    func testBackupFailureRollsBackAndDisablesStoreSafely() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let storeURL = directory.appendingPathComponent("Translator.sqlite")
        let storeFiles = [
            storeURL,
            URL(fileURLWithPath: storeURL.path + "-wal"),
            URL(fileURLWithPath: storeURL.path + "-shm"),
        ]
        for fileURL in storeFiles {
            try Data("not a sqlite database".utf8).write(to: fileURL)
        }
        var moveCount = 0
        let disabledStore = HistoryStore(storeURL: storeURL) { source, destination in
            moveCount += 1
            if moveCount == 2 {
                throw CocoaError(.fileWriteUnknown)
            }
            try FileManager.default.moveItem(at: source, to: destination)
        }

        XCTAssertFalse(disabledStore.isEnabled)
        XCTAssertTrue(storeFiles.allSatisfy {
            FileManager.default.fileExists(atPath: $0.path)
        })
        let directoryContents = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )
        XCTAssertFalse(directoryContents.contains { $0.lastPathComponent.contains(".corrupt-") })

        try disabledStore.save(
            TranslationRecordData(
                originalText: "Ignored",
                translatedText: "忽略",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            )
        )
        XCTAssertTrue(disabledStore.fetchRecent(limit: 10, offset: 0).isEmpty)
        XCTAssertEqual(disabledStore.totalCount(), 0)
        let enabledStore = HistoryStore(inMemory: true)
        try enabledStore.save(
            TranslationRecordData(
                originalText: "Existing",
                translatedText: "已有",
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4",
                provider: "OpenAI"
            )
        )
        let existingRecord = try XCTUnwrap(enabledStore.fetchRecent(limit: 1, offset: 0).first)
        try disabledStore.delete(existingRecord)
        try disabledStore.deleteAll()
    }
}
