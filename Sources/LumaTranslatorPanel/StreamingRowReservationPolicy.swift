import CoreGraphics

public enum RowReservationDecision: Equatable {
    case appendNow
    case appendAndReserve(targetPanelHeight: CGFloat)
    case reserve(targetPanelHeight: CGFloat)
    case gateUntilHeight(targetPanelHeight: CGFloat)
}

public enum StreamingRowReservationPolicy {
    public static func decision(
        currentContentHeight: CGFloat,
        candidateContentHeight: CGFloat,
        currentPanelHeight: CGFloat,
        boundedMaxPanelHeight: CGFloat,
        metrics: StreamingLayoutMetrics,
        currentVisibleContentHeight: CGFloat? = nil,
        pendingTargetPanelHeight: CGFloat? = nil
    ) -> RowReservationDecision {
        let currentVisibleContentHeight = max(
            0,
            currentVisibleContentHeight ?? currentPanelHeight - metrics.verticalPadding * 2
        )
        let remainingVisibleHeight = currentVisibleContentHeight - currentContentHeight
        let candidateNeedsMoreVisibleHeight = candidateContentHeight > currentVisibleContentHeight

        guard currentPanelHeight < boundedMaxPanelHeight else {
            return .appendNow
        }

        if let pendingTargetPanelHeight, currentPanelHeight < pendingTargetPanelHeight {
            return .gateUntilHeight(targetPanelHeight: pendingTargetPanelHeight)
        }

        let targetPanelHeight = min(
            boundedMaxPanelHeight,
            currentPanelHeight + metrics.rowReservationStep
        )

        guard candidateNeedsMoreVisibleHeight else {
            let remainingAfterCandidate = currentVisibleContentHeight - candidateContentHeight
            if remainingAfterCandidate < metrics.lineHeight {
                return .appendAndReserve(targetPanelHeight: targetPanelHeight)
            }
            return .appendNow
        }

        if remainingVisibleHeight >= metrics.lineHeight {
            return .appendAndReserve(targetPanelHeight: targetPanelHeight)
        }

        if targetPanelHeight == boundedMaxPanelHeight, candidateContentHeight > currentContentHeight {
            return .reserve(targetPanelHeight: targetPanelHeight)
        }

        return .reserve(targetPanelHeight: targetPanelHeight)
    }
}
