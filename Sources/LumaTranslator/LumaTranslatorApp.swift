import AppKit
import OSLog
import SwiftUI
import LumaTranslatorAppCore
import LumaTranslatorCore
import LumaTranslatorOnboarding
import LumaTranslatorServices
import LumaTranslatorSettings
import LumaTranslatorPanel
import LumaSelectionProbeCore

@main
struct LumaTranslatorApp: App {
    private static let onboardingLogger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LumaTranslator",
        category: "Onboarding"
    )

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var languageManager = LanguageManager.shared
    @StateObject private var settingsWindowState = SettingsWindowState.shared

    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some Scene {
        let _ = configureSettingsOpening()
        let _ = configureOnboardingOpening()

        Window(AppLocalization.string("window.settings", languageManager: languageManager), id: "settings") {
            AppearanceThemedContent {
                SettingsView(initialCategory: settingsWindowState.requestedCategory)
                    .frame(minWidth: 820, maxWidth: 820, minHeight: 480)
                    .environment(languageManager)
                    .environment(appDelegate.keychainService)
                    .environment(appDelegate.loginItemManager)
                    .environment(appDelegate.shortcutManager)
                    .environment(appDelegate.ignoredAppsManager)
                    .environment(appDelegate.historyStore)
                    .environment(appDelegate.sparkleUpdater)
                    .environment(appDelegate.translationService)
            }
        }
        .defaultSize(width: 820, height: 560)
        .defaultLaunchBehavior(.suppressed)

        Window(
            OnboardingLocalization.windowTitle(language: languageManager.appLanguage),
            id: "onboarding"
        ) {
            AppearanceThemedContent {
                OnboardingView(
                    dependencies: makeOnboardingDependencies(),
                    language: languageManager.appLanguage,
                    onDismissWithoutCompletion: {
                        appDelegate.endOnboardingPresentation()
                    }
                )
                .id(appDelegate.onboardingPresentationController.sessionID)
            }
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .defaultSize(width: 760, height: 520)
        .defaultLaunchBehavior(.suppressed)
    }

    private func configureSettingsOpening() {
        settingsWindowState.setOpenHandler { _ in
            openWindow(id: "settings")
            focusSettingsWindow()
        }
    }

    private func configureOnboardingOpening() {
        appDelegate.onboardingPresentationController.setPresentationHandler {
            openWindow(id: "onboarding")
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func makeOnboardingDependencies() -> OnboardingDependencies {
        let shortcuts = OnboardingShortcuts(
            translate: appDelegate.shortcutManager.shortcut(for: .globalTranslate)?.displayString
                ?? OnboardingShortcuts.defaults.translate,
            showHide: appDelegate.shortcutManager.shortcut(for: .showHide)?.displayString
                ?? OnboardingShortcuts.defaults.showHide,
            retranslate: appDelegate.shortcutManager.shortcut(for: .retranslate)?.displayString
                ?? OnboardingShortcuts.defaults.retranslate
        )
        let completionStore = OnboardingCompletionStore()
        let modelPreflight = ModelConfigurationPreflight(keychainService: appDelegate.keychainService)

        return OnboardingDependencies(
            isAccessibilityGranted: PermissionManager.check,
            requestAccessibility: PermissionManager.requestPermission,
            openAccessibilitySettings: PermissionManager.openSystemSettings,
            shortcuts: shortcuts,
            modelConfigurationNeedsAttention: modelPreflight.activeEndpointMissingRequiredAPIKey,
            complete: completionStore.complete,
            onPersistenceFailure: {
                Self.onboardingLogger.error("Failed to persist onboarding completion")
            },
            onComplete: completeOnboarding
        )
    }

    private func completeOnboarding(_ destination: OnboardingCompletionDestination) {
        dismissWindow(id: "onboarding")
        appDelegate.endOnboardingPresentation()

        guard destination == .models else { return }
        DispatchQueue.main.async {
            settingsWindowState.open(category: .models)
        }
    }

    private func focusSettingsWindow() {
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            let expectedTitle = AppLocalization.string("window.settings", languageManager: languageManager)
            guard let settingsWindow = NSApp.windows.first(where: { $0.title == expectedTitle }) else {
                return
            }
            settingsWindow.makeKeyAndOrderFront(nil)
            Self.lockWindowWidth(settingsWindow)
        }
    }

    private static func lockWindowWidth(_ window: NSWindow) {
        let width = window.frame.width
        window.styleMask.remove(.resizable)
        window.minSize = NSSize(width: width, height: 480)
        window.maxSize = NSSize(width: width, height: 800)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let historyLogger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LumaTranslator",
        category: "History"
    )

    // Shared service instances — used by both settings UI and AppCoordinator
    let keychainService = KeychainService()
    let appPreferences = UserDefaultsAppPreferences()
    lazy var translationService = TranslationService(
        keychainService: keychainService,
        translationPreferences: appPreferences
    )
    let loginItemManager = LoginItemManager()
    let shortcutManager = ShortcutManager()
    let ignoredAppsManager = IgnoredAppsManager()
    let historyStore = HistoryStore(
        initiallyEnabled: HistoryStore.initiallyEnabled()
    )
    let onboardingPresentationController = OnboardingPresentationController()
    lazy var sparkleUpdater = SparkleUpdater()
    lazy var historyWindowController = HistoryWindowController(
        historyStore: historyStore,
        languageManager: LanguageManager.shared
    )

    private var coordinator: AppCoordinator?
    private var statusItemController: StatusItemController?
    private var statusItemErrorPresenter: StatusItemErrorPresenter?
    private var enhancedTextCapturePrompt: StatusItemEnhancedTextCapturePrompt?
    private var accessibilityPermissionAlertController: AccessibilityPermissionAlertController?
    private var permissionAlertsEnabled = false
    private var openHistoryObserver: NSObjectProtocol?
    func applicationDidFinishLaunching(_ notification: Notification) {
        LegacyPreferencesMigrator.migrateProductionPreferencesIfNeeded()
        let requiresOnboarding = OnboardingCompletionStore().requiresOnboarding
        NSApp.setActivationPolicy(requiresOnboarding ? .regular : .accessory)

        let browserProvider = AppleScriptBrowserTextProvider()
        let resolver = SelectionResolver(browserTextProvider: browserProvider)
        let textCaptureProvider = SystemSelectionTextCaptureProvider(resolver: resolver)
        let statusItemErrorPresenter = StatusItemErrorPresenter(
            languageManager: LanguageManager.shared,
            openSettings: { [weak self] category in
                self?.openSettings(category: category)
            }
        )
        self.statusItemErrorPresenter = statusItemErrorPresenter
        let enhancedTextCapturePrompt = StatusItemEnhancedTextCapturePrompt()
        enhancedTextCapturePrompt.onWillShow = { [weak statusItemErrorPresenter] in
            statusItemErrorPresenter?.dismissOperationError()
        }
        statusItemErrorPresenter.onWillShow = { [weak enhancedTextCapturePrompt] in
            enhancedTextCapturePrompt?.dismissPrompt(as: .cancelled)
        }
        self.enhancedTextCapturePrompt = enhancedTextCapturePrompt
        statusItemController = StatusItemController(
            languageManager: LanguageManager.shared,
            errorPresenter: statusItemErrorPresenter,
            enhancedTextCapturePrompt: enhancedTextCapturePrompt,
            openSettings: { category in
                self.openSettings(category: category)
            },
            quit: {
                NSApplication.shared.terminate(nil)
            }
        )

        openHistoryObserver = NotificationCenter.default.addObserver(
            forName: .openHistoryWindow,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.historyWindowController.open()
            }
        }

        let endpointModelSelectionProvider = EndpointModelSelectionProvider(
            endpointStore: ModelEndpointStore(),
            catalogService: ModelCatalogService(keychainService: keychainService)
        )
        let panelAdapter = TranslationPanelAdapter(
            panelPreferences: appPreferences,
            clipboard: SystemClipboardWriter(),
            onOpenSettings: { [weak self] in
                self?.openSettings(category: .general)
            },
            onOpenModelSettings: { [weak self] in
                self?.openSettings(category: .models)
            },
            modelSelectionProvider: endpointModelSelectionProvider
        )

        let captureWorkflow = CaptureWorkflow(
            textCaptureProvider: textCaptureProvider,
            capturePreferences: appPreferences,
            enhancedTextCapturePrompt: enhancedTextCapturePrompt
        )
        let translationSessionCoordinator = TranslationSessionCoordinator(
            translationProvider: translationService,
            translationPreferences: appPreferences,
            targetLanguageWriter: appPreferences,
            modelSelectionProvider: endpointModelSelectionProvider,
            modelConfigurationChecker: ModelConfigurationPreflight(keychainService: keychainService),
            operationErrorPresenter: statusItemErrorPresenter,
            panel: panelAdapter,
            onTranslationCompleted: { [historyStore] translation in
                do {
                    try historyStore.save(
                        TranslationRecordData(
                            originalText: translation.originalText,
                            translatedText: translation.translatedText,
                            sourceLanguage: translation.sourceLanguage,
                            targetLanguage: translation.targetLanguage,
                            modelName: translation.modelName,
                            provider: translation.provider
                        )
                    )
                } catch {
                    Self.historyLogger.error(
                        "Failed to save translation history: \(error.localizedDescription)"
                    )
                }
            }
        )
        coordinator = AppCoordinator(
            captureWorkflow: captureWorkflow,
            translationSessionCoordinator: translationSessionCoordinator,
            panel: panelAdapter,
            shortcutManager: shortcutManager,
            ignoredAppsManager: ignoredAppsManager,
            operationErrorPresenter: statusItemErrorPresenter
        )
        coordinator?.start()
        accessibilityPermissionAlertController = AccessibilityPermissionAlertController(
            isPermissionGranted: ShortcutManager.isAccessibilityGranted,
            presenter: statusItemErrorPresenter
        )
        permissionAlertsEnabled = !requiresOnboarding
        if permissionAlertsEnabled {
            accessibilityPermissionAlertController?.refresh()
        }
        onboardingPresentationController.requestAutomaticPresentation(required: requiresOnboarding)
    }

    func endOnboardingPresentation() {
        guard onboardingPresentationController.isActive else { return }
        onboardingPresentationController.endPresentation()
        NSApp.setActivationPolicy(.accessory)
        permissionAlertsEnabled = true
        accessibilityPermissionAlertController?.refresh()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard permissionAlertsEnabled else {
            return
        }
        accessibilityPermissionAlertController?.refresh()
    }

    private func openSettings(category: SettingsCategory) {
        SettingsWindowState.shared.open(category: category)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let openHistoryObserver {
            NotificationCenter.default.removeObserver(openHistoryObserver)
        }
        coordinator?.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@MainActor
final class HistoryWindowController {
    private let historyStore: HistoryStore
    private let languageManager: LanguageManager
    private var window: NSWindow?

    init(historyStore: HistoryStore, languageManager: LanguageManager) {
        self.historyStore = historyStore
        self.languageManager = languageManager
    }

    func open() {
        let title = AppLocalization.string("history.title", languageManager: languageManager)
        let hostingController = NSHostingController(
            rootView: AppearanceThemedContent {
                HistoryViewerView()
                    .environment(historyStore)
                    .environment(languageManager)
            }
        )

        let window = self.window ?? makeWindow(title: title)
        window.title = title
        window.contentViewController = hostingController
        self.window = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(title: String) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.center()
        window.minSize = NSSize(width: 720, height: 460)
        window.setFrameAutosaveName("TranslationHistoryWindow")
        window.isReleasedWhenClosed = false
        return window
    }
}
