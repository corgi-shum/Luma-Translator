import AppKit
import SwiftUI

public enum AppearanceTheme: String, CaseIterable, Equatable {
    case light = "Light"
    case dark = "Dark"
    case system = "System"

    public init(storedValue: String) {
        self = Self(rawValue: storedValue) ?? .system
    }

    public var storedValue: String {
        rawValue
    }

    public var preferredColorScheme: ColorScheme? {
        swiftUIColorSchemeOverride
    }

    public var swiftUIColorSchemeOverride: ColorScheme? {
        switch self {
        case .light:
            .light
        case .dark:
            .dark
        case .system:
            nil
        }
    }

    public static func colorScheme(for appearance: NSAppearance) -> ColorScheme {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light
    }

    @MainActor
    public static var currentSystemColorScheme: ColorScheme {
        colorScheme(for: NSApplication.shared.effectiveAppearance)
    }

    public var nsAppearance: NSAppearance? {
        switch self {
        case .light:
            NSAppearance(named: .aqua)
        case .dark:
            NSAppearance(named: .darkAqua)
        case .system:
            nil
        }
    }

    @MainActor
    public func apply(to window: NSWindow?) {
        window?.appearance = nsAppearance
    }

    public static func current(defaults: UserDefaults = .standard) -> AppearanceTheme {
        AppearanceTheme(
            storedValue: defaults.string(forKey: SettingsStore.Keys.appearanceTheme)
                ?? SettingsStore.Defaults.appearanceTheme
        )
    }
}

public struct AppearanceThemedContent<Content: View>: View {
    @AppStorage(SettingsStore.Keys.appearanceTheme)
    private var storedTheme = SettingsStore.Defaults.appearanceTheme

    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        let theme = AppearanceTheme(storedValue: storedTheme)

        content
            .applyingAppearanceThemeColorScheme(theme)
            .background(
                WindowAppearanceApplicator(theme: theme)
                    .frame(width: 0, height: 0)
            )
    }
}

public extension View {
    func applyingAppearanceThemeColorScheme(_ theme: AppearanceTheme) -> some View {
        modifier(AppearanceThemeColorSchemeModifier(theme: theme))
    }
}

private struct AppearanceThemeColorSchemeModifier: ViewModifier {
    let theme: AppearanceTheme
    @State private var systemColorScheme = AppearanceTheme.currentSystemColorScheme

    func body(content: Content) -> some View {
        content
            .preferredColorScheme(theme.swiftUIColorSchemeOverride ?? systemColorScheme)
            .background(
                ApplicationAppearanceObserver { colorScheme in
                    systemColorScheme = colorScheme
                }
                .frame(width: 0, height: 0)
            )
    }
}

private struct WindowAppearanceApplicator: NSViewRepresentable {
    let theme: AppearanceTheme

    func makeNSView(context: Context) -> NSView {
        NSView(frame: .zero)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let window = nsView.window {
            theme.apply(to: window)
        } else {
            DispatchQueue.main.async { [weak nsView] in
                theme.apply(to: nsView?.window)
            }
        }
    }
}

private struct ApplicationAppearanceObserver: NSViewRepresentable {
    let onChange: (ColorScheme) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onChange: onChange)
    }

    func makeNSView(context: Context) -> NSView {
        context.coordinator.startObservingApplicationAppearance()
        return NSView(frame: .zero)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onChange = onChange
        context.coordinator.reportCurrentApplicationAppearance()
    }

    @MainActor
    final class Coordinator {
        var onChange: (ColorScheme) -> Void
        private var applicationAppearanceObservation: NSKeyValueObservation?

        init(onChange: @escaping (ColorScheme) -> Void) {
            self.onChange = onChange
        }

        func startObservingApplicationAppearance() {
            guard applicationAppearanceObservation == nil else { return }
            applicationAppearanceObservation = NSApplication.shared.observe(
                \.effectiveAppearance,
                options: [.initial, .new]
            ) { [weak self] _, change in
                guard let appearance = change.newValue else { return }
                let colorScheme = AppearanceTheme.colorScheme(for: appearance)
                Task { @MainActor [weak self] in
                    self?.onChange(colorScheme)
                }
            }
        }

        func reportCurrentApplicationAppearance() {
            onChange(AppearanceTheme.currentSystemColorScheme)
        }
    }
}
