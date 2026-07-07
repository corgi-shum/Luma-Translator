import Observation

@MainActor
@Observable
public final class OnboardingPresentationController {
    public private(set) var isActive = false
    public private(set) var sessionID = 0

    @ObservationIgnored
    private var presentationHandler: (() -> Void)?
    @ObservationIgnored
    private var hasPendingPresentation = false
    @ObservationIgnored
    private var deliveringPresentationHandlerGeneration: Int?
    @ObservationIgnored
    private var presentationHandlerGeneration = 0

    public init() {}

    public func setPresentationHandler(_ handler: @escaping () -> Void) {
        presentationHandlerGeneration &+= 1
        presentationHandler = handler
        deliverPendingPresentation()
    }

    public func clearPresentationHandler() {
        presentationHandlerGeneration &+= 1
        presentationHandler = nil
    }

    public func requestAutomaticPresentation(required: Bool) {
        guard required else { return }
        requestPresentation()
    }

    private func requestPresentation() {
        if !isActive {
            sessionID &+= 1
        }
        isActive = true

        if deliveringPresentationHandlerGeneration == presentationHandlerGeneration {
            return
        }

        hasPendingPresentation = true
        deliverPendingPresentation()
    }

    private func deliverPendingPresentation() {
        guard
            hasPendingPresentation,
            deliveringPresentationHandlerGeneration == nil,
            let presentationHandler
        else {
            return
        }

        let deliveredGeneration = presentationHandlerGeneration
        hasPendingPresentation = false
        deliveringPresentationHandlerGeneration = deliveredGeneration
        presentationHandler()
        deliveringPresentationHandlerGeneration = nil

        if presentationHandlerGeneration != deliveredGeneration {
            deliverPendingPresentation()
        }
    }

    public func endPresentation() {
        isActive = false
        hasPendingPresentation = false
    }
}
