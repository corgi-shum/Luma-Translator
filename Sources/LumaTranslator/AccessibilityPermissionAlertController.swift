import LumaTranslatorCore

@MainActor
public final class AccessibilityPermissionAlertController {
    private let isPermissionGranted: () -> Bool
    private let presenter: any OperationErrorPresenting
    private var isPresentingPermissionError = false

    public init(
        isPermissionGranted: @escaping () -> Bool,
        presenter: any OperationErrorPresenting
    ) {
        self.isPermissionGranted = isPermissionGranted
        self.presenter = presenter
    }

    public func refresh() {
        if isPermissionGranted() {
            guard isPresentingPermissionError else {
                return
            }
            isPresentingPermissionError = false
            presenter.dismissOperationError()
            return
        }

        guard !isPresentingPermissionError else {
            return
        }
        isPresentingPermissionError = true
        presenter.showOperationError(.accessibilityPermissionMissing)
    }
}
