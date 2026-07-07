import LumaTranslatorCore

@MainActor
public protocol OperationErrorPresenting: AnyObject {
    func showOperationError(_ error: AppOperationErrorPresentation)
    func dismissOperationError()
}

@MainActor
public final class NoOpOperationErrorPresenter: OperationErrorPresenting {
    public init() {}
    public func showOperationError(_ error: AppOperationErrorPresentation) {}
    public func dismissOperationError() {}
}
