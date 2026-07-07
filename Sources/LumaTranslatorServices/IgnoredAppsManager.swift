import Foundation
import Observation
import LumaTranslatorCore

@Observable
public final class IgnoredAppsManager {
    @ObservationIgnored
    private let key = SettingsStore.Keys.ignoredApps

    public private(set) var ignoredBundleIDs: [String] = [] {
        didSet { persist() }
    }

    public init() {
        ignoredBundleIDs = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    public func add(bundleID: String) {
        guard !ignoredBundleIDs.contains(bundleID) else { return }
        ignoredBundleIDs.append(bundleID)
    }

    public func remove(bundleID: String) {
        ignoredBundleIDs.removeAll { $0 == bundleID }
    }

    public func isIgnored(bundleID: String) -> Bool {
        ignoredBundleIDs.contains(bundleID)
    }

    private func persist() {
        UserDefaults.standard.set(ignoredBundleIDs, forKey: key)
    }
}
