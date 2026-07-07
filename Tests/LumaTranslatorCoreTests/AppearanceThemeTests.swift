import AppKit
import SwiftUI
import XCTest
@testable import LumaTranslatorCore

final class AppearanceThemeTests: XCTestCase {
    func testStoredValueParsing() {
        XCTAssertEqual(AppearanceTheme(storedValue: "Light"), .light)
        XCTAssertEqual(AppearanceTheme(storedValue: "Dark"), .dark)
        XCTAssertEqual(AppearanceTheme(storedValue: "System"), .system)
        XCTAssertEqual(AppearanceTheme(storedValue: "Unexpected"), .system)
        XCTAssertEqual(AppearanceTheme(storedValue: ""), .system)
    }

    func testStoredValueRoundTrip() {
        XCTAssertEqual(AppearanceTheme.light.storedValue, "Light")
        XCTAssertEqual(AppearanceTheme.dark.storedValue, "Dark")
        XCTAssertEqual(AppearanceTheme.system.storedValue, "System")
    }

    func testPreferredColorSchemeMapping() {
        XCTAssertEqual(AppearanceTheme.light.preferredColorScheme, .light)
        XCTAssertEqual(AppearanceTheme.dark.preferredColorScheme, .dark)
        XCTAssertNil(AppearanceTheme.system.preferredColorScheme)
    }

    func testSwiftUIColorSchemeOverrideMapping() {
        XCTAssertEqual(AppearanceTheme.light.swiftUIColorSchemeOverride, .light)
        XCTAssertEqual(AppearanceTheme.dark.swiftUIColorSchemeOverride, .dark)
        XCTAssertNil(AppearanceTheme.system.swiftUIColorSchemeOverride)
    }

    func testAppKitAppearanceMapping() {
        XCTAssertEqual(AppearanceTheme.light.nsAppearance?.name, .aqua)
        XCTAssertEqual(AppearanceTheme.dark.nsAppearance?.name, .darkAqua)
        XCTAssertNil(AppearanceTheme.system.nsAppearance)
    }

    @MainActor
    func testApplyingSystemThemeClearsForcedWindowAppearance() {
        let window = NSWindow()
        window.appearance = NSAppearance(named: .darkAqua)

        AppearanceTheme.system.apply(to: window)

        XCTAssertNil(window.appearance)
    }

    @MainActor
    func testThemedContentUpdatesExistingWindowAppearanceWhenStoredThemeChanges() {
        let defaults = UserDefaults.standard
        let previousTheme = defaults.string(forKey: SettingsStore.Keys.appearanceTheme)
        defaults.set("Dark", forKey: SettingsStore.Keys.appearanceTheme)
        defer {
            if let previousTheme {
                defaults.set(previousTheme, forKey: SettingsStore.Keys.appearanceTheme)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.appearanceTheme)
            }
        }

        let hostingView = NSHostingView(
            rootView: AppearanceThemedContent {
                Text("Theme probe")
            }
        )
        hostingView.frame = CGRect(x: 0, y: 0, width: 240, height: 120)
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }

        XCTAssertTrue(waitUntil { window.appearance?.name == .darkAqua })

        defaults.set("Light", forKey: SettingsStore.Keys.appearanceTheme)
        XCTAssertTrue(waitUntil { window.appearance?.name == .aqua })

        defaults.set("System", forKey: SettingsStore.Keys.appearanceTheme)
        XCTAssertTrue(
            waitUntil {
                window.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
            })
    }

    @MainActor
    func testThemedContentRefreshesSwiftUIColorSchemeWhenChangingFromDarkToSystemLight() {
        let defaults = UserDefaults.standard
        let previousTheme = defaults.string(forKey: SettingsStore.Keys.appearanceTheme)
        let app = NSApplication.shared
        let previousAppAppearance = app.appearance
        app.appearance = NSAppearance(named: .aqua)
        defaults.set("Dark", forKey: SettingsStore.Keys.appearanceTheme)
        defer {
            app.appearance = previousAppAppearance
            if let previousTheme {
                defaults.set(previousTheme, forKey: SettingsStore.Keys.appearanceTheme)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.appearanceTheme)
            }
        }

        let observedSchemes = ObservedColorSchemes()
        let hostingView = NSHostingView(
            rootView: AppearanceThemedContent {
                ColorSchemeProbe(observedSchemes: observedSchemes)
            }
        )
        hostingView.frame = CGRect(x: 0, y: 0, width: 240, height: 120)
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }

        XCTAssertTrue(waitUntil { observedSchemes.values.last == .dark })

        defaults.set("System", forKey: SettingsStore.Keys.appearanceTheme)

        XCTAssertTrue(waitUntil { observedSchemes.values.last == .light })
    }

    @MainActor
    func testThemedContentReturnsToCurrentSystemSchemeWithoutSystemAppearanceChange() {
        let defaults = UserDefaults.standard
        let previousTheme = defaults.string(forKey: SettingsStore.Keys.appearanceTheme)
        let app = NSApplication.shared
        let previousAppAppearance = app.appearance
        app.appearance = NSAppearance(named: .aqua)
        defaults.set("Dark", forKey: SettingsStore.Keys.appearanceTheme)
        defer {
            app.appearance = previousAppAppearance
            if let previousTheme {
                defaults.set(previousTheme, forKey: SettingsStore.Keys.appearanceTheme)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.appearanceTheme)
            }
        }

        let observedSchemes = ObservedColorSchemes()
        let hostingView = NSHostingView(
            rootView: AppearanceThemedContent {
                ColorSchemeProbe(observedSchemes: observedSchemes)
            }
        )
        hostingView.frame = CGRect(x: 0, y: 0, width: 240, height: 120)
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }

        XCTAssertTrue(waitUntil { observedSchemes.values.last == .dark })
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        defaults.set("System", forKey: SettingsStore.Keys.appearanceTheme)

        XCTAssertTrue(waitUntil { observedSchemes.values.last == .light })
    }

    @MainActor
    func testThemedContentFollowsSystemAppearanceAfterSystemThemeIsSelected() {
        let defaults = UserDefaults.standard
        let previousTheme = defaults.string(forKey: SettingsStore.Keys.appearanceTheme)
        let app = NSApplication.shared
        let previousAppAppearance = app.appearance
        app.appearance = NSAppearance(named: .aqua)
        defaults.set("System", forKey: SettingsStore.Keys.appearanceTheme)
        defer {
            app.appearance = previousAppAppearance
            if let previousTheme {
                defaults.set(previousTheme, forKey: SettingsStore.Keys.appearanceTheme)
            } else {
                defaults.removeObject(forKey: SettingsStore.Keys.appearanceTheme)
            }
        }

        let observedSchemes = ObservedColorSchemes()
        let hostingView = NSHostingView(
            rootView: AppearanceThemedContent {
                ColorSchemeProbe(observedSchemes: observedSchemes)
            }
        )
        hostingView.frame = CGRect(x: 0, y: 0, width: 240, height: 120)
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }

        XCTAssertTrue(waitUntil { observedSchemes.values.last == .light })

        app.appearance = NSAppearance(named: .darkAqua)

        XCTAssertTrue(waitUntil { observedSchemes.values.last == .dark })
    }

    func testCurrentReadsStoredThemeAndFallsBackToDefault() {
        let suiteName = "AppearanceThemeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(AppearanceTheme.current(defaults: defaults), .system)

        defaults.set("Dark", forKey: SettingsStore.Keys.appearanceTheme)
        XCTAssertEqual(AppearanceTheme.current(defaults: defaults), .dark)

        defaults.set("Unknown", forKey: SettingsStore.Keys.appearanceTheme)
        XCTAssertEqual(AppearanceTheme.current(defaults: defaults), .system)
    }

    @MainActor
    private func waitUntil(
        timeout: TimeInterval = 1,
        condition: @escaping () -> Bool
    ) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return true
            }
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
        return condition()
    }

    @MainActor
    private final class ObservedColorSchemes {
        var values: [ColorScheme] = []
    }

    private struct ColorSchemeProbe: View {
        @Environment(\.colorScheme) private var colorScheme
        let observedSchemes: ObservedColorSchemes

        var body: some View {
            Text("Theme probe")
                .onAppear {
                    observedSchemes.values.append(colorScheme)
                }
                .onChange(of: colorScheme) { _, newValue in
                    observedSchemes.values.append(newValue)
                }
        }
    }
}
