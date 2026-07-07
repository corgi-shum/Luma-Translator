import Foundation
@testable import LumaTranslatorOnboarding
import XCTest

@MainActor
final class OnboardingCompletionStoreTests: XCTestCase {
    func testMissingVersionRequiresOnboarding() {
        let defaults = makeIsolatedDefaults()
        let store = OnboardingCompletionStore(defaults: defaults)

        XCTAssertTrue(store.requiresOnboarding)
    }

    func testOlderVersionRequiresOnboarding() {
        let defaults = makeIsolatedDefaults()
        defaults.set(0, forKey: OnboardingCompletionStore.completionKey)
        let store = OnboardingCompletionStore(defaults: defaults)

        XCTAssertTrue(store.requiresOnboarding)
    }

    func testCurrentVersionDoesNotRequireOnboarding() {
        let defaults = makeIsolatedDefaults()
        defaults.set(
            OnboardingCompletionStore.currentVersion,
            forKey: OnboardingCompletionStore.completionKey
        )
        let store = OnboardingCompletionStore(defaults: defaults)

        XCTAssertFalse(store.requiresOnboarding)
    }

    func testFutureVersionDoesNotRequireOnboarding() {
        let defaults = makeIsolatedDefaults()
        defaults.set(
            OnboardingCompletionStore.currentVersion + 1,
            forKey: OnboardingCompletionStore.completionKey
        )
        let store = OnboardingCompletionStore(defaults: defaults)

        XCTAssertFalse(store.requiresOnboarding)
    }

    func testCompletePersistsCurrentVersion() {
        let defaults = makeIsolatedDefaults()
        let store = OnboardingCompletionStore(defaults: defaults)

        XCTAssertTrue(store.complete())
        XCTAssertEqual(
            defaults.integer(forKey: OnboardingCompletionStore.completionKey),
            OnboardingCompletionStore.currentVersion
        )
    }

    func testCompletePreservesFutureVersion() {
        let defaults = makeIsolatedDefaults()
        let futureVersion = OnboardingCompletionStore.currentVersion + 1
        defaults.set(futureVersion, forKey: OnboardingCompletionStore.completionKey)
        let store = OnboardingCompletionStore(defaults: defaults)

        XCTAssertTrue(store.complete())
        XCTAssertEqual(
            defaults.integer(forKey: OnboardingCompletionStore.completionKey),
            futureVersion
        )
    }

    func testCompleteReturnsFalseWhenPersistedValueDoesNotReadBack() {
        let store = OnboardingCompletionStore(
            readVersion: { 0 },
            writeVersion: { _ in }
        )

        XCTAssertFalse(store.complete())
    }

    private func makeIsolatedDefaults() -> UserDefaults {
        let suiteName = "OnboardingCompletionStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock {
            defaults.removePersistentDomain(forName: suiteName)
        }
        return defaults
    }
}
