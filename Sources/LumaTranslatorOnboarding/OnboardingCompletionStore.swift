import Foundation

@MainActor
public struct OnboardingCompletionStore {
    public static let completionKey = "onboarding.completedVersion"
    public static let currentVersion = 1

    private let readVersion: () -> Int
    private let writeVersion: (Int) -> Void

    public init(defaults: UserDefaults = .standard) {
        self.init(
            readVersion: { defaults.integer(forKey: Self.completionKey) },
            writeVersion: { defaults.set($0, forKey: Self.completionKey) }
        )
    }

    init(
        readVersion: @escaping () -> Int,
        writeVersion: @escaping (Int) -> Void
    ) {
        self.readVersion = readVersion
        self.writeVersion = writeVersion
    }

    public var requiresOnboarding: Bool {
        readVersion() < Self.currentVersion
    }

    @discardableResult
    public func complete() -> Bool {
        writeVersion(max(readVersion(), Self.currentVersion))
        return readVersion() >= Self.currentVersion
    }
}
