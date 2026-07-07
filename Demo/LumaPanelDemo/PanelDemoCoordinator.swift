import AppKit
import LumaTranslatorPanel

@MainActor
final class LumaPanelDemoCoordinator {
    private let viewModel = TranslationPanelViewModel()
    private lazy var panelController = FloatingTranslationPanelController(viewModel: viewModel)

    func showMockTranslation() {
        let keepPosition = PanelRetriggerPolicy.shouldKeepPosition(isPinned: viewModel.isPinned)
        viewModel.resetForNewStream(keepPin: true)
        panelController.present(anchor: NSEvent.mouseLocation, keepPosition: keepPosition)
        viewModel.startMockStreamInBackground()
    }
}
