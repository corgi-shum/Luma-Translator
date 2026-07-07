import AppKit
import SwiftUI
import LumaTranslatorCore

public struct TranslationPanelView: View {
    @Bindable var viewModel: TranslationPanelViewModel
    let onClose: () -> Void
    let onHeightChange: (CGFloat) -> Void
    let onRetranslate: () -> Void
    let onOpenSettings: (() -> Void)?
    let onOpenModelSettings: (() -> Void)?
    let modelMenuState: () -> TranslationModelMenuState?
    let onModelChange: (String) -> Void
    let onTargetLanguageChange: (String) -> Void
    let onAppearanceMetricsChange: (CGFloat, CGFloat) -> Void
    let onThemeAppearanceChange: (NSAppearance?) -> Void
    @State private var languageManager = LanguageManager.shared
    @AppStorage(SettingsStore.Keys.primaryTargetLanguage) private var targetLanguage = SettingsStore.Defaults
        .primaryTargetLanguage
    @AppStorage(SettingsStore.Keys.afterTranslationBehavior) private var afterTranslationBehavior = SettingsStore
        .Defaults.afterTranslationBehavior
    @AppStorage(SettingsStore.Keys.showOriginalText) private var showOriginalText = SettingsStore.Defaults
        .showOriginalText
    @AppStorage(SettingsStore.Keys.appearanceTheme) private var appearanceTheme = SettingsStore.Defaults.appearanceTheme
    @AppStorage(SettingsStore.Keys.appearanceFontSize) private var appearanceFontSize = SettingsStore.Defaults
        .appearanceFontSize
    @AppStorage(SettingsStore.Keys.appearanceLineSpacing) private var appearanceLineSpacing = SettingsStore.Defaults
        .appearanceLineSpacing
    @AppStorage(SettingsStore.Keys.appearanceGlassMaterial) private var appearanceGlassMaterial = SettingsStore.Defaults
        .appearanceGlassMaterial
    @AppStorage(SettingsStore.Keys.appearanceGlassOpacity) private var appearanceGlassOpacity = SettingsStore.Defaults
        .appearanceGlassOpacity
    @AppStorage(SettingsStore.Keys.appearancePanelWidth) private var appearancePanelWidth = SettingsStore.Defaults
        .appearancePanelWidth
    @AppStorage(SettingsStore.Keys.appearanceCornerRadius) private var appearanceCornerRadius = SettingsStore.Defaults
        .appearanceCornerRadius
    @AppStorage(SettingsStore.Keys.appearanceShadowIntensity) private var appearanceShadowIntensity = SettingsStore
        .Defaults.appearanceShadowIntensity

    public init(
        viewModel: TranslationPanelViewModel,
        onClose: @escaping () -> Void,
        onHeightChange: @escaping (CGFloat) -> Void,
        onRetranslate: @escaping () -> Void = {},
        onOpenSettings: (() -> Void)? = nil,
        onOpenModelSettings: (() -> Void)? = nil,
        modelMenuState: @escaping () -> TranslationModelMenuState? = { nil },
        onModelChange: @escaping (String) -> Void = { _ in },
        onTargetLanguageChange: @escaping (String) -> Void = { _ in },
        onAppearanceMetricsChange: @escaping (CGFloat, CGFloat) -> Void = { _, _ in },
        onThemeAppearanceChange: @escaping (NSAppearance?) -> Void = { _ in }
    ) {
        self.viewModel = viewModel
        self.onClose = onClose
        self.onHeightChange = onHeightChange
        self.onRetranslate = onRetranslate
        self.onOpenSettings = onOpenSettings
        self.onOpenModelSettings = onOpenModelSettings
        self.modelMenuState = modelMenuState
        self.onModelChange = onModelChange
        self.onTargetLanguageChange = onTargetLanguageChange
        self.onAppearanceMetricsChange = onAppearanceMetricsChange
        self.onThemeAppearanceChange = onThemeAppearanceChange
    }
    @State private var lastScrollMetrics: ScrollMetrics?
    @State private var isUserScrolling = false
    @State private var copyFeedbackGeneration = 0
    @State private var originalTextVisibleHeight: CGFloat = 0
    @State private var originalTextFullHeight: CGFloat = 0
    @State private var originalTextPreviewHeight: CGFloat = 0

    public var body: some View {
        ZStack {
            PanelGlassBackground(
                cornerRadius: panelCornerRadius,
                material: panelGlassMaterial,
                opacity: panelGlassOpacity
            )

            VStack(alignment: .leading, spacing: 0) {
                header

                contentRegions
                    .padding(.top, 12)

                panelActions
            }
            .padding(.horizontal, PanelConstants.horizontalPadding)
            .padding(.top, PanelConstants.verticalPadding)
            .padding(.bottom, panelBottomPadding)
        }
        .frame(width: panelWidth)
        .clipShape(RoundedRectangle(cornerRadius: panelCornerRadius, style: .continuous))
        .shadow(
            color: .black.opacity(panelShadowOpacity),
            radius: panelShadowRadius,
            x: 0,
            y: panelShadowYOffset
        )
        .padding(panelShadowOutset)
        .applyingAppearanceThemeColorScheme(panelTheme)
        .onAppear {
            updateLayoutMetricsFromAppearance()
            reportAppearanceMetrics()
            reportThemeAppearance()
        }
        .onChange(of: viewModel.actionAvailability) { _, _ in
            reportContentHeightChange()
        }
        .onChange(of: appearanceTheme) { _, _ in
            reportThemeAppearance()
        }
        .onChange(of: appearanceFontSize) { _, _ in
            updateLayoutMetricsFromAppearance()
        }
        .onChange(of: appearanceLineSpacing) { _, _ in
            updateLayoutMetricsFromAppearance()
        }
        .onChange(of: appearancePanelWidth) { _, _ in
            updateLayoutMetricsFromAppearance()
            reportAppearanceMetrics()
            reportContentHeightChange()
        }
        .onChange(of: appearanceShadowIntensity) { _, _ in
            reportAppearanceMetrics()
            reportContentHeightChange()
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                onOpenSettings?()
            } label: {
                settingsLogo
            }
            .buttonStyle(.borderless)
            .help(settingsHelpText)
            .accessibilityLabel(localized("panel.settings"))
            .accessibilityHint(settingsHelpText)
            .disabled(onOpenSettings == nil)

            modelMenu

            Spacer(minLength: 0)

            Picker(localized("panel.targetLanguage"), selection: targetLanguageSelection) {
                ForEach(targetLanguages, id: \.rawValue) { language in
                    Text(language.displayName).tag(language.rawValue)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
            .frame(width: 122)
            .help(localized("panel.targetLanguage"))
            .accessibilityLabel(localized("panel.targetLanguage"))

            Button {
                viewModel.togglePin()
            } label: {
                Image(systemName: viewModel.isPinned ? "pin.fill" : "pin")
            }
            .buttonStyle(.borderless)
            .help(viewModel.isPinned ? localized("panel.unpin") : localized("panel.pin"))
            .accessibilityLabel(viewModel.isPinned ? localized("panel.unpin") : localized("panel.pin"))

            Button {
                onClose()
            } label: {
                Image(systemName: viewModel.isStreaming ? "stop.fill" : "xmark")
            }
            .buttonStyle(.borderless)
            .help(viewModel.isStreaming ? localized("panel.stopAndClose") : localized("panel.close"))
            .accessibilityLabel(viewModel.isStreaming ? localized("panel.stopAndClose") : localized("panel.close"))
        }
        .font(.system(size: 13, weight: .medium))
    }

    @ViewBuilder
    private var modelMenu: some View {
        if let state = modelMenuState() {
            Menu {
                ForEach(state.candidateModelNames, id: \.self) { modelName in
                    Button {
                        onModelChange(modelName)
                    } label: {
                        if modelName == state.currentModelName {
                            Label(modelName, systemImage: "checkmark")
                        } else {
                            Text(modelName)
                        }
                    }
                }
                Divider()
                Button {
                    onOpenModelSettings?()
                } label: {
                    Label(localized("panel.openModelSettings"), systemImage: "gearshape")
                }
                .disabled(onOpenModelSettings == nil)
            } label: {
                Text(shortModelName(state.currentModelName))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 128, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .buttonStyle(.borderless)
            .controlSize(.small)
            .help(localized("panel.model"))
            .accessibilityLabel(localized("panel.model"))
        }
    }

    private var displayedText: String {
        viewModel.translatedText.isEmpty ? localized("panel.translating") : viewModel.translatedText
    }

    private var errorDisplay: PanelErrorDisplay {
        PanelErrorDisplayPolicy.display(
            streamingState: viewModel.streamingState,
            translatedText: viewModel.translatedText
        )
    }

    private var candidateMeasurementText: String? {
        guard let candidate = viewModel.candidateReleasedText else { return nil }
        return viewModel.translatedText + candidate
    }

    private var panelBottomPadding: CGFloat {
        isActionRowOccupyingLayout ? PanelConstants.actionBarBottomSpacing : PanelConstants.verticalPadding
    }

    private var isActionRowOccupyingLayout: Bool {
        let availability = viewModel.actionAvailability
        return availability.canCopy || availability.canRetranslate || viewModel.retiringActionAvailability != nil
    }

    private func translationText(_ text: String, isPlaceholder: Bool = false) -> some View {
        Text(text)
            .font(.system(size: panelFontSize))
            .lineSpacing(panelLineSpacing)
            .foregroundStyle(isPlaceholder ? .secondary : .primary)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var panelWidth: CGFloat {
        PanelAppearanceSettings.panelWidth(for: appearancePanelWidth)
    }

    private var panelTextWidth: CGFloat {
        panelWidth - PanelConstants.horizontalPadding * 2
    }

    private var panelFontSize: CGFloat {
        PanelAppearanceSettings.fontSize(appearanceFontSize)
    }

    private var panelLineSpacing: CGFloat {
        PanelAppearanceSettings.lineSpacing(appearanceLineSpacing)
    }

    private var originalTextFontSize: CGFloat {
        max(12, panelFontSize - 1)
    }

    private var originalTextLineHeight: CGFloat {
        let font = NSFont.systemFont(ofSize: originalTextFontSize)
        return ceil(font.boundingRectForFont.height + panelLineSpacing)
    }

    private var originalTextMaxExpandedHeight: CGFloat {
        OriginalTextLayoutPolicy.maximumExpandedHeight(lineHeight: originalTextLineHeight)
    }

    private var shouldScrollOriginalText: Bool {
        OriginalTextLayoutPolicy.shouldScroll(
            isExpanded: viewModel.isOriginalTextExpanded,
            fullHeight: originalTextFullHeight,
            maximumExpandedHeight: originalTextMaxExpandedHeight
        )
    }

    private var currentOriginalTextVisibleHeight: CGFloat {
        OriginalTextLayoutPolicy.visibleHeight(
            isVisible: shouldRenderOriginalTextControl,
            isExpanded: viewModel.isOriginalTextExpanded,
            fullHeight: originalTextFullHeight,
            previewHeight: originalTextPreviewHeight,
            maximumExpandedHeight: originalTextMaxExpandedHeight
        )
    }

    private var originalRegionTextDividerSpacing: CGFloat {
        OriginalTextLayoutPolicy.textToDividerSpacing
    }

    private var originalRegionDividerHeight: CGFloat {
        OriginalTextLayoutPolicy.dividerHeight
    }

    private var originalRegionToTranslationSpacing: CGFloat {
        OriginalTextLayoutPolicy.dividerToTranslationSpacing
    }

    private var originalTextSupplementalHeight: CGFloat {
        OriginalTextLayoutPolicy.supplementalHeight(
            isVisible: shouldRenderOriginalTextControl,
            visibleTextHeight: originalTextVisibleHeight
        )
    }

    private var panelCornerRadius: CGFloat {
        PanelAppearanceSettings.cornerRadius(appearanceCornerRadius)
    }

    private var panelGlassMaterial: NSVisualEffectView.Material {
        PanelAppearanceSettings.material(for: appearanceGlassMaterial)
    }

    private var panelGlassOpacity: CGFloat {
        PanelAppearanceSettings.opacity(appearanceGlassOpacity)
    }

    private var panelShadowIntensity: CGFloat {
        PanelAppearanceSettings.shadowIntensity(appearanceShadowIntensity)
    }

    private var panelShadowOpacity: CGFloat {
        0.22 * panelShadowIntensity
    }

    private var panelShadowRadius: CGFloat {
        18 * panelShadowIntensity
    }

    private var panelShadowYOffset: CGFloat {
        10 * panelShadowIntensity
    }

    private var panelShadowOutset: CGFloat {
        PanelAppearanceSettings.shadowOutset(for: panelShadowIntensity)
    }

    private var panelTheme: AppearanceTheme {
        AppearanceTheme(storedValue: appearanceTheme)
    }

    private var currentLayoutMetrics: StreamingLayoutMetrics {
        let font = NSFont.systemFont(ofSize: panelFontSize)
        let lineHeight = ceil(font.boundingRectForFont.height + panelLineSpacing)
        return StreamingLayoutMetrics(
            fontSize: panelFontSize,
            lineSpacing: panelLineSpacing,
            lineHeight: lineHeight,
            textWidth: panelTextWidth
        )
    }

    private func updateLayoutMetricsFromAppearance() {
        let metrics = currentLayoutMetrics
        guard viewModel.layoutMetrics != metrics else { return }
        viewModel.layoutMetrics = metrics
    }

    private func reportAppearanceMetrics() {
        onAppearanceMetricsChange(panelWidth, panelShadowOutset)
    }

    private func reportThemeAppearance() {
        onThemeAppearanceChange(panelTheme.nsAppearance)
    }

    private var contentRegions: some View {
        VStack(alignment: .leading, spacing: originalRegionToTranslationSpacing) {
            originalTextRegion
            scrollContent
        }
        .onChange(of: viewModel.originalText) { _, _ in
            updateOriginalVisibleHeight()
        }
        .onChange(of: showOriginalText) { _, _ in
            updateOriginalVisibleHeight()
            reportContentHeightChange()
        }
        .onChange(of: viewModel.isOriginalTextExpanded) { _, _ in
            updateOriginalVisibleHeight()
            reportContentHeightChange()
        }
        .onChange(of: originalTextVisibleHeight) { _, _ in
            reportContentHeightChange()
        }
    }

    @ViewBuilder
    private var originalTextRegion: some View {
        let originalText = viewModel.originalText
        let maxExpandedHeight = originalTextMaxExpandedHeight
        if showOriginalText, !originalText.isEmpty {
            VStack(alignment: .leading, spacing: originalRegionTextDividerSpacing) {
                Group {
                    if shouldScrollOriginalText {
                        ScrollView(.vertical, showsIndicators: true) {
                            originalTextLabel(lineLimit: nil)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    toggleOriginalTextExpansion()
                                }
                        }
                        .frame(height: min(originalTextVisibleHeight, maxExpandedHeight))
                    } else {
                        originalTextLabel(lineLimit: viewModel.isOriginalTextExpanded ? nil : 3)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                toggleOriginalTextExpansion()
                            }
                    }
                }
                .help(
                    viewModel.isOriginalTextExpanded
                        ? localized("panel.originalText.collapse") : localized("panel.originalText.expand")
                )
                .accessibilityLabel(
                    viewModel.isOriginalTextExpanded
                        ? localized("panel.originalText.collapse") : localized("panel.originalText.expand"))

                Divider()
                    .opacity(0.45)
                    .frame(height: originalRegionDividerHeight)
            }
            .background {
                originalTextHeightMeasurements
            }
            .animation(.easeOut(duration: 0.18), value: viewModel.isOriginalTextExpanded)
        }
    }

    private var originalTextHeightMeasurements: some View {
        ZStack(alignment: .topLeading) {
            originalTextLabel(lineLimit: nil)
                .hidden()
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: OriginalTextFullHeightKey.self, value: proxy.size.height)
                    }
                }

            originalTextLabel(lineLimit: 3)
                .hidden()
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: OriginalTextPreviewHeightKey.self, value: proxy.size.height)
                    }
                }
        }
        .onPreferenceChange(OriginalTextFullHeightKey.self) { height in
            originalTextFullHeight = height
            updateOriginalVisibleHeight()
        }
        .onPreferenceChange(OriginalTextPreviewHeightKey.self) { height in
            originalTextPreviewHeight = height
            updateOriginalVisibleHeight()
        }
    }

    private var scrollContent: some View {
        ScrollViewReader { proxy in
            GeometryReader { viewportProxy in
                Group {
                    if viewModel.isPanelAtMaxHeight {
                        ScrollView(.vertical, showsIndicators: true) {
                            translationContent
                        }
                        .coordinateSpace(name: "translationPanelScroll")
                    } else {
                        translationContent
                            .frame(maxWidth: .infinity, alignment: .top)
                            .clipped()
                    }
                }
                .overlay(alignment: .top) {
                    translationContent
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .background {
                            GeometryReader { proxy in
                                Color.clear.preference(key: ContentHeightKey.self, value: proxy.size.height)
                            }
                        }
                }
                .overlay(alignment: .top) {
                    if let candidateMeasurementText {
                        translationText(candidateMeasurementText)
                            .hidden()
                            .background {
                                GeometryReader { proxy in
                                    Color.clear.preference(
                                        key: CandidateContentMeasurementKey.self,
                                        value: CandidateContentMeasurement(
                                            id: viewModel.candidateMeasurementID,
                                            height: proxy.size.height
                                        )
                                    )
                                }
                            }
                    }
                }
                .onPreferenceChange(ContentHeightKey.self) { height in
                    viewModel.contentHeight = height
                    reportContentHeightChange()
                    if ScrollFollowMetricsPolicy.shouldAutoScrollAfterContentHeightChange(
                        scrollFollowState: viewModel.scrollFollowState,
                        isUserScrolling: isUserScrolling,
                        lastMetrics: lastScrollMetrics
                    ) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onPreferenceChange(CandidateContentMeasurementKey.self) { measurement in
                    guard measurement.height > 0,
                        viewModel.candidateReleasedText != nil,
                        measurement.id == viewModel.candidateMeasurementID
                    else { return }
                    viewModel.applyCandidateMeasurement(height: measurement.height)
                }
                .onChange(of: viewModel.requestedPanelHeight) { _, requestedHeight in
                    guard requestedHeight != nil else { return }
                    reportContentHeightChange()
                }
                .onAppear {
                    viewModel.visibleContentHeight = viewportProxy.size.height
                }
                .onChange(of: viewportProxy.size) { _, size in
                    viewModel.visibleContentHeight = size.height
                    reportContentHeightChange()
                }
                .onChange(of: viewModel.isPanelAtMaxHeight) { _, isMax in
                    if isMax {
                        Task { @MainActor in
                            proxy.scrollTo("bottom", anchor: .bottom)
                        }
                    }
                }
                .onScrollGeometryChange(
                    for: ScrollMetrics.self,
                    of: { geometry in
                        ScrollMetrics(
                            viewportHeight: geometry.containerSize.height,
                            contentHeight: geometry.contentSize.height,
                            offsetY: max(0, geometry.contentOffset.y)
                        )
                    },
                    action: { oldMetrics, newMetrics in
                        updateScrollFollow(
                            previous: oldMetrics,
                            current: newMetrics,
                            proxy: proxy
                        )
                    }
                )
                .onScrollPhaseChange { _, newPhase in
                    isUserScrolling = newPhase.isScrolling
                    guard newPhase.isScrolling, let lastScrollMetrics else { return }
                    if ScrollFollowMetricsPolicy.shouldEnterReadingHistory(
                        scrollFollowState: viewModel.scrollFollowState,
                        previous: lastScrollMetrics,
                        current: lastScrollMetrics,
                        isUserScrolling: true
                    ) {
                        viewModel.scrollFollowState = .userReadingHistory
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if ScrollFollowMetricsPolicy.shouldShowJumpToLatestButton(
                        scrollFollowState: viewModel.scrollFollowState,
                        isInternalScrollingEnabled: viewModel.isInternalScrollingEnabled
                    ) {
                        Button {
                            viewModel.scrollFollowState = .followingBottom
                            proxy.scrollTo("bottom", anchor: .bottom)
                        } label: {
                            Image(systemName: "arrow.down")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(localized("panel.jumpToLatest"))
                        .accessibilityLabel(localized("panel.jumpToLatest"))
                        .padding(.trailing, 6)
                        .padding(.bottom, 6)
                    }
                }
            }
            .frame(minHeight: 44)
        }
    }

    @ViewBuilder
    private var translationContent: some View {
        switch errorDisplay {
        case .empty(let error):
            inlineErrorView(error)
        case .partial(let error):
            VStack(alignment: .leading, spacing: 10) {
                translationBody(
                    text: displayedText,
                    isPlaceholder: false,
                    showsLoading: false
                )
                partialErrorNote(error)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .none:
            translationBody(
                text: displayedText,
                isPlaceholder: viewModel.translatedText.isEmpty,
                showsLoading: viewModel.isWaitingForFirstStreamText
            )
        }

        Color.clear
            .frame(height: 1)
            .id("bottom")
    }

    private func translationBody(
        text: String,
        isPlaceholder: Bool,
        showsLoading: Bool
    ) -> some View {
        Group {
            if showsLoading {
                BreathingLoadingIndicator()
                    .padding(.leading, BreathingLoadingIndicator.leadingVisualInset)
                    .padding(.top, BreathingLoadingIndicator.topVisualInset)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
            } else {
                translationText(text, isPlaceholder: isPlaceholder)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inlineErrorView(_ error: TranslationErrorPresentation) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(localizedDynamic(error.titleKey))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(localizedDynamic(error.messageKey))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let detail = error.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(detail)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }

    private func partialErrorNote(_ error: TranslationErrorPresentation) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(localized("panel.error.partial"))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)

                if let detail = error.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(detail)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var shouldRenderOriginalTextControl: Bool {
        showOriginalText && !viewModel.originalText.isEmpty
    }

    private func toggleOriginalTextExpansion() {
        guard shouldRenderOriginalTextControl else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            viewModel.isOriginalTextExpanded.toggle()
        }
        updateOriginalVisibleHeight()
    }

    private func updateOriginalVisibleHeight() {
        let nextHeight = currentOriginalTextVisibleHeight
        guard abs(originalTextVisibleHeight - nextHeight) >= 0.5 else { return }
        originalTextVisibleHeight = nextHeight
    }

    private func reportContentHeightChange() {
        onHeightChange(originalTextSupplementalHeight)
    }

    private func originalTextLabel(lineLimit: Int?) -> some View {
        Text(viewModel.originalText)
            .font(.system(size: originalTextFontSize))
            .lineSpacing(panelLineSpacing)
            .foregroundStyle(.secondary)
            .lineLimit(lineLimit)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var panelActions: some View {
        let availability = viewModel.actionAvailability
        if availability.canCopy || availability.canRetranslate {
            actionRow(availability: availability, isRetiring: false)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.14), value: availability)
        } else if let retiringAvailability = viewModel.retiringActionAvailability {
            actionRow(availability: retiringAvailability, isRetiring: true)
                .opacity(viewModel.isActionRowRetirementVisible ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.16), value: viewModel.isActionRowRetirementVisible)
        }
    }

    private func actionRow(availability: PanelActionAvailability, isRetiring: Bool) -> some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)

            if availability.canCopy {
                Button {
                    if !isRetiring {
                        copyTranslation()
                    }
                } label: {
                    Image(systemName: viewModel.didCopyTranslation ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help(viewModel.didCopyTranslation ? localized("panel.copied") : localized("panel.copy"))
                .accessibilityLabel(viewModel.didCopyTranslation ? localized("panel.copied") : localized("panel.copy"))
                .disabled(isRetiring)
            }

            if availability.canRetranslate {
                Button {
                    if !isRetiring {
                        onRetranslate()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help(localized("panel.retranslate"))
                .accessibilityLabel(localized("panel.retranslate"))
                .disabled(isRetiring)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .frame(maxWidth: .infinity)
        .frame(height: PanelConstants.actionBarHeight)
        .padding(.top, PanelConstants.actionBarTopSpacing)
    }

    private func copyTranslation() {
        guard viewModel.actionAvailability.canCopy else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(viewModel.translatedText, forType: .string)
        viewModel.markTranslationCopied()
        copyFeedbackGeneration += 1
        if afterTranslationBehavior == "Hide after copy" {
            onClose()
            return
        }
        let generation = copyFeedbackGeneration
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard generation == copyFeedbackGeneration else { return }
            viewModel.clearCopyFeedback()
        }
    }

    private func updateScrollFollow(
        previous previousMetrics: ScrollMetrics?,
        current metrics: ScrollMetrics,
        proxy: ScrollViewProxy
    ) {
        defer { lastScrollMetrics = metrics }

        if ScrollFollowMetricsPolicy.shouldRestoreFollowingBottom(
            scrollFollowState: viewModel.scrollFollowState,
            current: metrics
        ) {
            viewModel.scrollFollowState = .followingBottom
            return
        }

        if ScrollFollowMetricsPolicy.shouldEnterReadingHistory(
            scrollFollowState: viewModel.scrollFollowState,
            previous: previousMetrics ?? lastScrollMetrics,
            current: metrics,
            isUserScrolling: isUserScrolling
        ) {
            viewModel.scrollFollowState = .userReadingHistory
            return
        }

        if ScrollFollowMetricsPolicy.shouldAutoCorrectToBottom(
            scrollFollowState: viewModel.scrollFollowState,
            isUserScrolling: isUserScrolling
        ) {
            Task { @MainActor in
                guard viewModel.scrollFollowState == .followingBottom else { return }
                proxy.scrollTo("bottom", anchor: .bottom)
            }
        }
    }

    private var targetLanguages: [TranslationLanguage] {
        [.chinese, .english, .japanese, .korean]
    }

    private var targetLanguageSelection: Binding<String> {
        Binding(
            get: {
                supportedTargetLanguageRawValues.contains(targetLanguage)
                    ? targetLanguage
                    : SettingsStore.Defaults.primaryTargetLanguage
            },
            set: { newValue in
                guard supportedTargetLanguageRawValues.contains(newValue) else {
                    targetLanguage = SettingsStore.Defaults.primaryTargetLanguage
                    return
                }
                guard targetLanguage != newValue else { return }
                targetLanguage = newValue
                onTargetLanguageChange(newValue)
            }
        )
    }

    private var supportedTargetLanguageRawValues: Set<String> {
        Set(targetLanguages.map(\.rawValue))
    }

    private var settingsHelpText: String {
        guard onOpenSettings != nil else {
            return localized("panel.settingsUnavailable")
        }
        return localized("panel.settings")
    }

    private func shortModelName(_ modelName: String) -> String {
        if modelName.hasPrefix("openai/") {
            return String(modelName.dropFirst("openai/".count))
        }
        return modelName
    }

    @ViewBuilder
    private var settingsLogo: some View {
        if let image = menuBarLogoImage() {
            Image(nsImage: image)
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: 18, height: 18)
        } else {
            Image(systemName: "text.bubble")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 18, height: 18)
        }
    }

    private func menuBarLogoImage() -> NSImage? {
        guard let imageURL = Bundle.module.url(forResource: "MenuBarIcon", withExtension: "svg"),
            let image = NSImage(contentsOf: imageURL)
        else {
            return nil
        }

        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        image.accessibilityDescription = "Translator"
        return image
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        AppLocalization.string(key, languageManager: languageManager)
    }

    private func localizedDynamic(_ key: String) -> String {
        AppLocalization.string(key, languageManager: languageManager)
    }
}
