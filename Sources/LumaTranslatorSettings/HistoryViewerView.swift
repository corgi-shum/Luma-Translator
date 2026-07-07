import SwiftUI
import LumaTranslatorCore
import LumaTranslatorServices

public struct HistoryViewerView: View {
    @Environment(HistoryStore.self) private var historyStore
    @Environment(LanguageManager.self) private var languageManager
    @State private var viewModel: HistoryViewerModel?

    public init() {}

    public var body: some View {
        Group {
            if let viewModel {
                HistoryViewerContent(viewModel: viewModel)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(localized("history.title"))
        .onAppear {
            if viewModel == nil {
                let model = HistoryViewerModel(historyStore: historyStore)
                model.refresh()
                viewModel = model
            } else {
                viewModel?.refresh()
            }
        }
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        AppLocalization.string(key, languageManager: languageManager)
    }
}

private struct HistoryViewerContent: View {
    @Environment(LanguageManager.self) private var languageManager
    @Bindable var viewModel: HistoryViewerModel
    @State private var showingClearConfirmation = false
    @State private var deleteErrorMessage: String?

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 360)
        } detail: {
            detail
        }
        .toolbar {
            ToolbarItem {
                Button(role: .destructive) {
                    showingClearConfirmation = true
                } label: {
                    Label(localized("history.clearAll"), systemImage: "trash")
                }
                .disabled(viewModel.records.isEmpty)
            }
        }
        .confirmationDialog(
            localized("history.clearAll.confirmation.title"),
            isPresented: $showingClearConfirmation,
            titleVisibility: .visible
        ) {
            Button(localized("history.clearAll.confirmation.delete"), role: .destructive) {
                deleteAll()
            }
            Button(localized("history.cancel"), role: .cancel) {}
        } message: {
            Text(localized("history.clearAll.confirmation.message"))
        }
        .alert(localized("history.deleteError.title"), isPresented: deleteErrorBinding) {
            Button(localized("history.ok")) {}
        } message: {
            Text(deleteErrorMessage ?? localized("history.deleteError.message"))
        }
    }

    private var sidebar: some View {
        Group {
            if viewModel.records.isEmpty {
                ContentUnavailableView(
                    localized("history.empty.title"),
                    systemImage: "clock.arrow.circlepath",
                    description: Text(localized("history.empty.description"))
                )
            } else if viewModel.filteredRecords.isEmpty {
                ContentUnavailableView.search(text: viewModel.searchText)
            } else {
                List(selection: $viewModel.selectedRecordID) {
                    ForEach(viewModel.filteredRecords, id: \.id) { record in
                        HistoryRecordRow(record: record)
                            .tag(record.id)
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .searchable(
            text: $viewModel.searchText,
            placement: .sidebar,
            prompt: localized("history.search.placeholder")
        )
        .onChange(of: viewModel.searchText) {
            if !viewModel.filteredRecords.contains(where: { $0.id == viewModel.selectedRecordID }) {
                viewModel.selectedRecordID = viewModel.filteredRecords.first?.id
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let record = viewModel.selectedRecord {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    detailHeader(for: record)
                    textSection(title: localized("history.original"), text: record.originalText)
                    textSection(title: localized("history.translation"), text: record.translatedText)

                    Button(role: .destructive) {
                        deleteSelected()
                    } label: {
                        Label(localized("history.deleteSelected"), systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(.background)
        } else {
            ContentUnavailableView(
                localized("history.noSelection.title"),
                systemImage: "text.magnifyingglass",
                description: Text(localized("history.noSelection.description"))
            )
        }
    }

    private func detailHeader(for record: TranslationRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                .font(.title2.weight(.semibold))
            Text(metadata(for: record))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func textSection(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)

            Text(text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func deleteSelected() {
        do {
            try viewModel.deleteSelected()
        } catch {
            deleteErrorMessage = error.localizedDescription
        }
    }

    private func deleteAll() {
        do {
            try viewModel.deleteAll()
        } catch {
            deleteErrorMessage = error.localizedDescription
        }
    }

    private var deleteErrorBinding: Binding<Bool> {
        Binding(
            get: { deleteErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    deleteErrorMessage = nil
                }
            }
        )
    }

    private func metadata(for record: TranslationRecord) -> String {
        "\(record.sourceLanguage) → \(record.targetLanguage) · \(record.provider) · \(record.modelName)"
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        AppLocalization.string(key, languageManager: languageManager)
    }
}

private struct HistoryRecordRow: View {
    let record: TranslationRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(record.translatedText)
                .font(.body)
                .lineLimit(1)

            Text(record.originalText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(spacing: 6) {
                Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                Text("·")
                Text(record.targetLanguage)
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}
