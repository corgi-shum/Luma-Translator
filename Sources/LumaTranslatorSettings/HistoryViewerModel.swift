import Foundation
import Observation
import LumaTranslatorServices

@MainActor
@Observable
public final class HistoryViewerModel {
    public var records: [TranslationRecord] = []
    public var selectedRecordID: UUID?
    public var searchText = ""

    private let historyStore: HistoryStore
    private let fetchLimit: Int

    public init(historyStore: HistoryStore, fetchLimit: Int = 500) {
        self.historyStore = historyStore
        self.fetchLimit = fetchLimit
    }

    public var filteredRecords: [TranslationRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return records }

        return records.filter { record in
            record.originalText.localizedCaseInsensitiveContains(query)
                || record.translatedText.localizedCaseInsensitiveContains(query)
        }
    }

    public var selectedRecord: TranslationRecord? {
        guard let selectedRecordID else { return nil }
        return records.first { $0.id == selectedRecordID }
    }

    public func refresh() {
        records = historyStore.fetchRecent(limit: fetchLimit, offset: 0)
        if let selectedRecordID,
            records.contains(where: { $0.id == selectedRecordID })
        {
            return
        }
        selectedRecordID = records.first?.id
    }

    public func deleteSelected() throws {
        guard let selectedRecordID,
            let selectedIndex = records.firstIndex(where: { $0.id == selectedRecordID })
        else { return }

        let record = records[selectedIndex]
        try historyStore.delete(record)
        refresh()

        guard !records.isEmpty else {
            self.selectedRecordID = nil
            return
        }
        self.selectedRecordID = records[min(selectedIndex, records.count - 1)].id
    }

    public func deleteAll() throws {
        try historyStore.deleteAll()
        refresh()
        selectedRecordID = nil
    }
}
