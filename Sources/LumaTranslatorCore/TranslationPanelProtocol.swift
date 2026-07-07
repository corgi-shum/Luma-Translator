import CoreGraphics
import Foundation

@MainActor
public protocol TranslationSessionControlling: AnyObject {
    var request: TranslationRequest { get }
    func retry() -> AsyncStream<TranslationStreamEvent>
    func changeTargetLanguage(to targetLanguage: String) -> AsyncStream<TranslationStreamEvent>
    func changeModel(to modelName: String) -> AsyncStream<TranslationStreamEvent>?
}

/// Protocol for displaying a floating translation panel.
@MainActor
public protocol TranslationPanelProtocol: AnyObject {
    func showTranslation(
        session: any TranslationSessionControlling,
        stream: AsyncStream<TranslationStreamEvent>,
        anchor: CGPoint?
    )

    /// Hides the panel.
    func hide()

    /// Retranslates the currently retained session, when one exists.
    func retranslateCurrentSession()
}
