import SwiftUI

public struct ScrollMetrics: Equatable, Sendable {
    public var viewportHeight: CGFloat
    public var contentHeight: CGFloat
    public var offsetY: CGFloat

    public var isNearBottom: Bool {
        contentHeight - viewportHeight - offsetY < 24
    }
    public init(viewportHeight: CGFloat, contentHeight: CGFloat, offsetY: CGFloat) {
        self.viewportHeight = viewportHeight
        self.contentHeight = contentHeight
        self.offsetY = offsetY
    }
}

public enum ScrollFollowMetricsPolicy {
    private static let offsetTolerance: CGFloat = 0.5

    public static func shouldEnterReadingHistory(
        scrollFollowState: ScrollFollowState,
        previous: ScrollMetrics?,
        current: ScrollMetrics,
        isUserScrolling: Bool
    ) -> Bool {
        guard scrollFollowState == .followingBottom, !current.isNearBottom else {
            return false
        }
        if isUserScrolling {
            return true
        }
        guard let previous else {
            return false
        }
        return current.offsetY < previous.offsetY - offsetTolerance
    }

    public static func shouldRestoreFollowingBottom(
        scrollFollowState: ScrollFollowState,
        current: ScrollMetrics
    ) -> Bool {
        scrollFollowState == .userReadingHistory && current.isNearBottom
    }

    public static func shouldPauseFollowingBottom(
        previous: ScrollMetrics?,
        current: ScrollMetrics,
        isUserScrolling: Bool
    ) -> Bool {
        shouldEnterReadingHistory(
            scrollFollowState: .followingBottom,
            previous: previous,
            current: current,
            isUserScrolling: isUserScrolling
        )
    }

    public static func shouldAutoScrollAfterContentHeightChange(
        scrollFollowState: ScrollFollowState,
        isUserScrolling: Bool,
        lastMetrics: ScrollMetrics?
    ) -> Bool {
        guard scrollFollowState == .followingBottom, !isUserScrolling else {
            return false
        }
        guard let lastMetrics else {
            return true
        }
        return lastMetrics.isNearBottom
    }

    public static func shouldAutoCorrectToBottom(
        scrollFollowState: ScrollFollowState,
        isUserScrolling: Bool
    ) -> Bool {
        scrollFollowState == .followingBottom && !isUserScrolling
    }

    public static func shouldShowJumpToLatestButton(
        scrollFollowState: ScrollFollowState,
        isInternalScrollingEnabled: Bool
    ) -> Bool {
        scrollFollowState == .userReadingHistory && isInternalScrollingEnabled
    }

    public static func isInternalScrollingEnabled(contentHeight: CGFloat, maxPanelHeight: CGFloat) -> Bool {
        let paddedContentHeight = contentHeight + PanelConstants.verticalPadding * 2
        return paddedContentHeight > maxPanelHeight
    }
}

public struct ScrollMetricsKey: PreferenceKey {
    public static let defaultValue = ScrollMetrics(viewportHeight: 0, contentHeight: 0, offsetY: 0)

    public static func reduce(value: inout ScrollMetrics, nextValue: () -> ScrollMetrics) {
        value = nextValue()
    }
}

public struct ContentHeightKey: PreferenceKey {
    public static let defaultValue: CGFloat = 0

    public static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

public struct CandidateContentMeasurement: Equatable, Sendable {
    public var id: Int
    public var height: CGFloat

    public init(id: Int, height: CGFloat) {
        self.id = id
        self.height = height
    }
}

public struct CandidateContentMeasurementKey: PreferenceKey {
    public static let defaultValue = CandidateContentMeasurement(id: 0, height: 0)

    public static func reduce(value: inout CandidateContentMeasurement, nextValue: () -> CandidateContentMeasurement) {
        value = nextValue()
    }
}

public struct OriginalTextFullHeightKey: PreferenceKey {
    public static let defaultValue: CGFloat = 0

    public static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

public struct OriginalTextPreviewHeightKey: PreferenceKey {
    public static let defaultValue: CGFloat = 0

    public static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
