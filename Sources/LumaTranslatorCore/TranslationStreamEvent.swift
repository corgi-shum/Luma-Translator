import Foundation

public struct TranslationErrorPresentation: Sendable, Equatable {
    public let titleKey: String
    public let messageKey: String
    public let detail: String?

    public init(
        titleKey: String = "panel.error.title",
        messageKey: String,
        detail: String? = nil
    ) {
        self.titleKey = titleKey
        self.messageKey = messageKey
        self.detail = detail
    }
}

public enum TranslationStreamEvent: Sendable, Equatable {
    case token(String)
    case failed(TranslationErrorPresentation)
}
