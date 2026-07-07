import SwiftUI
import LumaTranslatorCore

public struct SettingsView: View {
    @Environment(LanguageManager.self) private var languageManager
    private let initialCategory: SettingsCategory
    @State private var selectedCategory: SettingsCategory?
    @State private var searchText = ""

    public init(initialCategory: SettingsCategory = .general) {
        self.initialCategory = initialCategory
        _selectedCategory = State(initialValue: initialCategory)
    }

    private var searchResults: [SearchableSetting] {
        _ = languageManager.appLanguage
        return SearchSettings.filter(query: searchText)
    }

    public var body: some View {
        let _ = languageManager.appLanguage

        NavigationSplitView {
            List(SettingsCategory.allCases, selection: $selectedCategory) { category in
                Label(category.title, systemImage: category.systemImage)
                    .tag(category)
            }
            .searchable(
                text: $searchText,
                placement: .sidebar,
                prompt: AppLocalization.string("settings.search.prompt", languageManager: languageManager)
            )
            .searchSuggestions {
                ForEach(searchResults) { result in
                    Button {
                        selectedCategory = result.category
                        searchText = ""
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: result.category.systemImage)
                                .frame(width: 16)
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.title)
                                    .foregroundStyle(.primary)
                                Text(result.category.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(AppLocalization.string("window.settings", languageManager: languageManager))
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 240)
        } detail: {
            detailView(for: selectedCategory ?? .general)
        }
        .onChange(of: initialCategory) { _, newCategory in
            selectedCategory = newCategory
        }
        .environment(languageManager)
    }

    @ViewBuilder
    private func detailView(for category: SettingsCategory) -> some View {
        switch category {
        case .general:
            GeneralSettingsView()
        case .translation:
            TranslationSettingsView()
        case .languages:
            LanguagesSettingsView()
        case .models:
            ModelsSettingsView()
        case .privacy:
            PrivacySettingsView()
        case .shortcuts:
            ShortcutsSettingsView()
        case .about:
            AboutSettingsView()
        case .appearance:
            AppearanceSettingsView()
        }
    }
}

#Preview {
    SettingsView()
        .frame(width: 820, height: 560)
        .environment(LanguageManager.shared)
}
