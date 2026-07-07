import Foundation

public enum SelectionFailureCategory: String, Sendable {
    case accessibilityPermissionMissing
    case noTargetApplication
    case noUsableAXRoot
    case selectionNotFoundInTree
    case selectionRangeEmpty
    case selectionAttributesUnsupported
    case textMarkerRangeUnsupported
    case textMarkerRangeConversionFailed
    case axSelectionNotExposedByApp
    case scanLimitReached
    case clipboardCopyFailed
}

public enum RootDiagnosticSource: String, Sendable {
    case systemWideFocusedElement
    case appFocusedElement
    case focusedWindow
    case mainWindow
    case visibleWindow
}

public enum ExtractionStrategy: String, Sendable {
    case selectedText
    case selectedRangeStringForRange
    case selectedRangeValue
    case parameterizedRange
    case selectedTextMarkerRange
}

public enum StrategyAttemptOutcome: String, Sendable {
    case success
    case empty
    case unsupported
    case conversionFailed
    case axError
}

public struct RootDiagnostic: Sendable {
    public let source: RootDiagnosticSource
    public let role: String?
    public let subrole: String?

    public init(source: RootDiagnosticSource, role: String?, subrole: String?) {
        self.source = source
        self.role = role
        self.subrole = subrole
    }
}

public struct StrategyAttemptDiagnostic: Sendable {
    public let strategy: ExtractionStrategy
    public let role: String?
    public let attribute: String
    public let outcome: StrategyAttemptOutcome

    public init(strategy: ExtractionStrategy, role: String?, attribute: String, outcome: StrategyAttemptOutcome) {
        self.strategy = strategy
        self.role = role
        self.attribute = attribute
        self.outcome = outcome
    }
}

public struct SelectionDiagnostics: Sendable {
    public let failureCategory: SelectionFailureCategory?
    public let roots: [RootDiagnostic]
    public let attempts: [StrategyAttemptDiagnostic]
    public let scannedNodeCount: Int
    public let scanLimitReached: Bool
    public let bestCandidateRole: String?
    public let bestCandidateSubrole: String?

    public init(
        failureCategory: SelectionFailureCategory?,
        roots: [RootDiagnostic] = [],
        attempts: [StrategyAttemptDiagnostic] = [],
        scannedNodeCount: Int = 0,
        scanLimitReached: Bool = false,
        bestCandidateRole: String? = nil,
        bestCandidateSubrole: String? = nil
    ) {
        self.failureCategory = failureCategory
        self.roots = roots
        self.attempts = attempts
        self.scannedNodeCount = scannedNodeCount
        self.scanLimitReached = scanLimitReached
        self.bestCandidateRole = bestCandidateRole
        self.bestCandidateSubrole = bestCandidateSubrole
    }

    public var shortFailureSummary: String {
        let category = failureCategory?.rawValue ?? "none"
        let best = bestCandidateRole ?? "(none)"
        let limit = scanLimitReached ? "; limit=reached" : ""
        return "\(category); best=\(best); scanned=\(scannedNodeCount)\(limit)"
    }

    public var debugSummary: String {
        let rootText = roots.map { root in
            "root=\(root.source.rawValue):\(root.role ?? "(null)")"
        }.joined(separator: "|")
        let attemptText = attempts.map { attempt in
            let role = attempt.role.map { "@\($0)" } ?? ""
            return "\(attempt.strategy.rawValue)\(role):\(attempt.attribute)=\(attempt.outcome.rawValue)"
        }.joined(separator: "|")
        return "diagnostics[\(shortFailureSummary); roots=\(rootText); attempts=\(attemptText)]"
    }
}
