import SwiftUI
import LumaTranslatorCore
import LumaTranslatorServices

struct ModelsSettingsView: View {
    @Environment(KeychainService.self) private var keychainService
    @Environment(LanguageManager.self) private var languageManager
    @State private var viewModel: ModelsSettingsViewModel?
    @State private var showingAddEndpoint = false

    var body: some View {
        SettingsPage(title: localized("settings.models.title")) {
            if let viewModel {
                VStack(alignment: .leading, spacing: 16) {
                    endpointSelectorBar(viewModel)
                    endpointDetail(viewModel)
                }
            } else {
                ProgressView()
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = ModelsSettingsViewModel(keychainService: keychainService)
            }
        }
        .sheet(isPresented: $showingAddEndpoint) {
            AddEndpointSheet { template in
                viewModel?.createEndpoint(from: template)
                showingAddEndpoint = false
            }
        }
    }

    private func endpointSelectorBar(_ viewModel: ModelsSettingsViewModel) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.endpoints) { endpoint in
                    let isActive = endpoint.id == viewModel.selectedEndpointID
                    let status = viewModel.connectionStatus(for: endpoint.id)

                    Button {
                        viewModel.selectEndpoint(id: endpoint.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(endpoint.displayName)
                                    .font(.callout.weight(.medium))
                                    .lineLimit(1)
                                if isActive {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                }
                            }
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(status.color)
                                    .frame(width: 5, height: 5)
                                Text(status.label(languageManager: languageManager))
                                    .font(.caption2)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            isActive
                                ? Color.accentColor
                                : Color.clear,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .foregroundStyle(isActive ? .white : .primary)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isActive ? Color.clear : Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showingAddEndpoint = true
                } label: {
                    Image(systemName: "plus")
                        .font(.callout)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        )
                }
                .buttonStyle(.plain)
                .help(localized("settings.models.addEndpoint"))
            }
        }
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        AppLocalization.string(key, languageManager: languageManager)
    }

    private func endpointDetail(_ viewModel: ModelsSettingsViewModel) -> some View {
        Group {
            if let endpoint = viewModel.selectedEndpoint {
                SettingsSection(title: endpoint.displayName) {
                    EndpointDetailRows(endpoint: endpoint, viewModel: viewModel, keychainService: keychainService)
                }
            }
        }
    }
}

private struct EndpointDetailRows: View {
    @Environment(LanguageManager.self) private var languageManager
    let endpoint: ModelEndpoint
    @Bindable var viewModel: ModelsSettingsViewModel
    let keychainService: KeychainService
    @State private var apiKey = ""
    @State private var showAPIKey = false
    @State private var hasStoredAPIKey = false
    @State private var isEditingAPIKey = false

    var body: some View {
        SettingsRow(localized("settings.models.name")) {
            TextField(
                "",
                text: Binding(
                    get: { endpoint.displayName },
                    set: { value in viewModel.updateSelectedEndpoint { $0.displayName = value } }
                )
            )
            .textFieldStyle(.roundedBorder)
        }

        SettingsDivider()

        SettingsRow(localized("settings.models.provider")) {
            Picker(
                "",
                selection: Binding(
                    get: { endpoint.providerKind },
                    set: { value in viewModel.updateSelectedEndpoint { $0.providerKind = value } }
                )
            ) {
                ForEach(ProviderKind.allCases, id: \.self) { kind in
                    Text(kind.displayName).tag(kind)
                }
            }
            .labelsHidden()
            .frame(width: 180)
        }

        SettingsDivider()

        SettingsRow(localized("settings.models.baseURL")) {
            TextField(
                "",
                text: Binding(
                    get: { endpoint.baseURL },
                    set: { value in viewModel.updateSelectedEndpoint { $0.baseURL = value } }
                )
            )
            .textFieldStyle(.roundedBorder)
        }

        SettingsDivider()

        SettingsRow(localized("settings.models.apiKey")) {
            apiKeyField
        }

        SettingsDivider()

        SettingsRow(localized("settings.models.model")) {
            ModelSelector(
                text: Binding(
                    get: { endpoint.defaultModel },
                    set: { value in viewModel.updateSelectedEndpoint { $0.defaultModel = value } }
                ),
                candidates: viewModel.modelCandidates
            )
        }

        SettingsDivider()

        SettingsRow(localized("settings.models.modelList")) {
            HStack(spacing: 8) {
                if let message = viewModel.refreshFailureMessage {
                    InlineActionFailureMessage(message)
                }

                Button {
                    Task { await viewModel.refreshModels() }
                } label: {
                    switch viewModel.refreshState {
                    case .idle:
                        Label(localized("settings.models.refreshModels"), systemImage: "arrow.clockwise")
                    case .refreshing:
                        Label(localized("settings.models.refreshing"), systemImage: "arrow.triangle.2.circlepath")
                    case .success:
                        Label(localized("settings.models.refreshed"), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    case .failure:
                        Label(localized("settings.models.retry"), systemImage: "exclamationmark.circle.fill")
                            .foregroundStyle(.red)
                    }
                }
                .disabled(viewModel.refreshState == .refreshing)
            }
        }

        SettingsDivider()

        SettingsRow(localized("settings.models.connection")) {
            HStack(spacing: 8) {
                if let message = viewModel.connectionFailureMessage {
                    InlineActionFailureMessage(message)
                }

                Button {
                    Task { await viewModel.testConnection() }
                } label: {
                    switch viewModel.connectionTestState {
                    case .untested:
                        Label(localized("settings.models.testConnection"), systemImage: "network")
                    case .testing:
                        Label(localized("settings.models.testing"), systemImage: "arrow.triangle.2.circlepath")
                    case .success:
                        Label(localized("settings.models.connected"), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    case .failure:
                        Label(localized("settings.models.retry"), systemImage: "exclamationmark.circle.fill")
                            .foregroundStyle(.red)
                    }
                }
                .disabled(viewModel.connectionTestState == .testing)
            }
        }

        SettingsDivider()

        SettingsRow(localized("settings.models.deleteEndpoint")) {
            Button(role: .destructive) {
                viewModel.deleteSelectedEndpoint()
            } label: {
                Image(systemName: "trash")
            }
            .disabled(viewModel.endpoints.count <= 1)
        }
        .onAppear {
            resetAPIKeyField()
        }
        .onChange(of: endpoint.id) {
            resetAPIKeyField()
        }
    }

    @ViewBuilder
    private var apiKeyField: some View {
        if hasStoredAPIKey && !isEditingAPIKey {
            HStack(spacing: 8) {
                Text(localized("settings.models.apiKey.saved"))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    loadStoredAPIKey(revealing: false)
                } label: {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.borderless)
                .help(localized("settings.models.editAPIKey"))

                Button {
                    loadStoredAPIKey(revealing: true)
                } label: {
                    Image(systemName: "eye")
                }
                .buttonStyle(.borderless)
                .help(localized("settings.models.showAPIKey"))
            }
        } else {
            HStack(spacing: 4) {
                if showAPIKey {
                    TextField("", text: apiKeyBinding)
                        .textFieldStyle(.roundedBorder)
                } else {
                    SecureField("", text: apiKeyBinding)
                        .textFieldStyle(.roundedBorder)
                }
                Button {
                    showAPIKey.toggle()
                } label: {
                    Image(systemName: showAPIKey ? "eye.slash" : "eye")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help(showAPIKey ? localized("settings.models.hideAPIKey") : localized("settings.models.showAPIKey"))
            }
        }
    }

    private var apiKeyBinding: Binding<String> {
        Binding(
            get: { apiKey },
            set: { value in
                apiKey = value
                isEditingAPIKey = true
                try? keychainService.save(apiKey: value, account: endpoint.apiKeyReference)
                hasStoredAPIKey = keychainService.contains(account: endpoint.apiKeyReference)
            }
        )
    }

    private func resetAPIKeyField() {
        apiKey = ""
        showAPIKey = false
        isEditingAPIKey = false
        hasStoredAPIKey = keychainService.contains(account: endpoint.apiKeyReference)
    }

    private func loadStoredAPIKey(revealing: Bool) {
        apiKey = keychainService.retrieve(account: endpoint.apiKeyReference) ?? ""
        showAPIKey = revealing
        isEditingAPIKey = true
        hasStoredAPIKey = true
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        AppLocalization.string(key, languageManager: languageManager)
    }

}

private struct InlineActionFailureMessage: View {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var body: some View {
        Text(message)
            .font(.caption)
            .foregroundStyle(.red)
            .lineLimit(2)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 220, alignment: .trailing)
    }
}

private struct ModelSelector: View {
    @Environment(LanguageManager.self) private var languageManager
    @Binding var text: String
    let candidates: [String]
    @State private var isCustom = false

    private static let customTag = "__custom__"

    var body: some View {
        if isCustom || !candidates.contains(text) {
            HStack(spacing: 6) {
                TextField(
                    AppLocalization.string("settings.models.modelName", languageManager: languageManager), text: $text
                )
                .textFieldStyle(.roundedBorder)
                Button {
                    isCustom = false
                    if !candidates.contains(text), let first = candidates.first {
                        text = first
                    }
                } label: {
                    Image(systemName: "chevron.down.circle")
                }
                .help(AppLocalization.string("settings.models.switchToPicker", languageManager: languageManager))
                .buttonStyle(.borderless)
            }
            .frame(width: 260)
        } else {
            Picker("", selection: $text) {
                ForEach(candidates, id: \.self) { model in
                    Text(model).tag(model)
                }
                Divider()
                Text(AppLocalization.string("settings.models.customModel", languageManager: languageManager)).tag(
                    Self.customTag)
            }
            .labelsHidden()
            .frame(width: 260)
            .onChange(of: text) {
                if text == Self.customTag {
                    isCustom = true
                    text = ""
                }
            }
        }
    }
}

private struct AddEndpointSheet: View {
    @Environment(LanguageManager.self) private var languageManager
    let onSelect: (ModelEndpointTemplate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(AppLocalization.string("settings.models.addEndpoint", languageManager: languageManager))
                .font(.title2.weight(.semibold))

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
                ForEach(ModelEndpointTemplate.allCases) { template in
                    Button {
                        onSelect(template)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(template.displayName)
                                .font(.headline)
                            Text(template.baseURL.isEmpty ? "OpenAI-compatible" : template.baseURL)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(24)
        .frame(width: 560)
    }
}
