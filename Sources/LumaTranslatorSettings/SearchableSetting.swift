import Foundation

struct SearchableSetting: Identifiable {
    let id: String
    let title: String
    let description: String?
    let category: SettingsCategory
    let keywords: [String]
    let localizedKeywords: [String]
}

enum SearchSettings {
    static func filter(query: String) -> [SearchableSetting] {
        guard !query.isEmpty else { return [] }
        let lowercased = query.lowercased()
        return SettingsCategory.allCases
            .flatMap(\.searchableItems)
            .filter { item in
                item.title.lowercased().contains(lowercased)
                    || item.description?.lowercased().contains(lowercased) == true
                    || item.keywords.contains { $0.lowercased().contains(lowercased) }
                    || item.localizedKeywords.contains { $0.contains(lowercased) }
            }
    }
}
