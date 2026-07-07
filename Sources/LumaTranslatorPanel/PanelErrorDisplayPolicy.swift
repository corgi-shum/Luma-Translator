import LumaTranslatorCore

public enum PanelErrorDisplay: Equatable {
    case none
    case empty(TranslationErrorPresentation)
    case partial(TranslationErrorPresentation)
}

public enum PanelErrorDisplayPolicy {
    public static func display(
        streamingState: StreamingState,
        translatedText: String
    ) -> PanelErrorDisplay {
        guard case .failed(let error) = streamingState else {
            return .none
        }
        return translatedText.isEmpty ? .empty(error) : .partial(error)
    }
}
