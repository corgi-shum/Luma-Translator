import XCTest
@testable import LumaTranslatorSettings
@testable import LumaTranslatorServices
import LumaTranslatorCore

@MainActor
final class HistoryViewerModelTests: XCTestCase {
    func testSearchMatchesOriginalText() throws {
        let (store, sut) = makeSUT()
        try save(in: store, original: "Open the preferences window", translated: "打开设置窗口")
        try save(in: store, original: "Copy the translation", translated: "复制译文")
        sut.refresh()

        sut.searchText = "preferences"

        XCTAssertEqual(sut.filteredRecords.map(\.originalText), ["Open the preferences window"])
    }

    func testSearchMatchesTranslatedText() throws {
        let (store, sut) = makeSUT()
        try save(in: store, original: "Open the preferences window", translated: "打开设置窗口")
        try save(in: store, original: "Copy the translation", translated: "复制译文")
        sut.refresh()

        sut.searchText = "复制"

        XCTAssertEqual(sut.filteredRecords.map(\.translatedText), ["复制译文"])
    }

    func testSearchIsCaseInsensitive() throws {
        let (store, sut) = makeSUT()
        try save(in: store, original: "Streaming Translation", translated: "流式翻译")
        sut.refresh()

        sut.searchText = "streaming"

        XCTAssertEqual(sut.filteredRecords.map(\.originalText), ["Streaming Translation"])
    }

    func testDeleteSelectedRecordSelectsNextAvailableRecord() throws {
        let (store, sut) = makeSUT()
        try save(in: store, original: "First", translated: "第一")
        try save(in: store, original: "Second", translated: "第二")
        try save(in: store, original: "Third", translated: "第三")
        sut.refresh()
        let originalIDs = sut.records.map(\.id)
        sut.selectedRecordID = originalIDs[1]

        try sut.deleteSelected()

        XCTAssertEqual(sut.records.count, 2)
        XCTAssertFalse(sut.records.map(\.id).contains(originalIDs[1]))
        XCTAssertEqual(sut.selectedRecordID, originalIDs[2])
    }

    func testDeleteAllClearsRecordsAndSelection() throws {
        let (store, sut) = makeSUT()
        try save(in: store, original: "First", translated: "第一")
        try save(in: store, original: "Second", translated: "第二")
        sut.refresh()

        try sut.deleteAll()

        XCTAssertTrue(sut.records.isEmpty)
        XCTAssertNil(sut.selectedRecordID)
    }

    private func makeSUT() -> (HistoryStore, HistoryViewerModel) {
        let store = HistoryStore(inMemory: true)
        return (store, HistoryViewerModel(historyStore: store))
    }

    private func save(in store: HistoryStore, original: String, translated: String) throws {
        try store.save(
            TranslationRecordData(
                originalText: original,
                translatedText: translated,
                sourceLanguage: "English",
                targetLanguage: "Chinese",
                modelName: "gpt-4.1",
                provider: "OpenAI"
            ))
    }
}
