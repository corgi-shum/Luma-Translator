import LumaTranslatorCore

public enum PanelVisibilityState: Equatable {
    case hidden
    case showing
    case visible
    case hiding
}

public enum StreamingState: Equatable {
    case idle
    case streaming
    case completed
    case cancelled
    case failed(TranslationErrorPresentation)
}

public enum ScrollFollowState: Equatable {
    case followingBottom
    case userReadingHistory

    public static func next(current: ScrollFollowState, isNearBottom: Bool) -> ScrollFollowState {
        if isNearBottom {
            return .followingBottom
        }
        return current == .followingBottom ? .userReadingHistory : current
    }
}

public enum PanelDismissalPolicy {
    public static func shouldDismissForOutsideClick(isPinned: Bool, streamingState: StreamingState) -> Bool {
        guard !isPinned else { return false }
        switch streamingState {
        case .idle, .completed, .cancelled, .failed:
            return true
        case .streaming:
            return false
        }
    }
}

public enum PanelRetriggerPolicy {
    public static func shouldKeepPosition(isPinned: Bool) -> Bool {
        isPinned
    }
}

public struct PanelActionAvailability: Equatable {
    public let canCopy: Bool
    public let canRetranslate: Bool

    public init(canCopy: Bool, canRetranslate: Bool) {
        self.canCopy = canCopy
        self.canRetranslate = canRetranslate
    }
}

public enum PanelActionPolicy {
    public static func availability(
        streamingState: StreamingState,
        translatedText: String
    ) -> PanelActionAvailability {
        switch streamingState {
        case .idle:
            return PanelActionAvailability(canCopy: false, canRetranslate: false)
        case .streaming:
            return PanelActionAvailability(canCopy: false, canRetranslate: false)
        case .completed:
            return PanelActionAvailability(
                canCopy: !translatedText.isEmpty,
                canRetranslate: true
            )
        case .cancelled:
            return PanelActionAvailability(canCopy: false, canRetranslate: true)
        case .failed:
            return PanelActionAvailability(
                canCopy: !translatedText.isEmpty,
                canRetranslate: true
            )
        }
    }
}
