import ApplicationServices
import Foundation

public struct AXTreeScanResult {
    public let extraction: AXTextExtraction
    public let element: AXUIElement
    public let focusSource: FocusSource
    public let scannedNodeCount: Int
    public let scanLimitReached: Bool
}

public struct AXTreeScanAttempt {
    public let result: AXTreeScanResult?
    public let scannedNodeCount: Int
    public let scanLimitReached: Bool
    public let attempts: [StrategyAttemptDiagnostic]
}

public final class AXTreeScanner {
    public struct Limits: Sendable {
        public let maxNodes: Int
        public let maxDepth: Int

        public init(maxNodes: Int, maxDepth: Int) {
            self.maxNodes = maxNodes
            self.maxDepth = maxDepth
        }

        public static let `default` = Limits(maxNodes: 1000, maxDepth: 12)
    }

    private let extractor: AXTextExtractor
    private let limits: Limits

    public init(extractor: AXTextExtractor = AXTextExtractor(), limits: Limits = .default) {
        self.extractor = extractor
        self.limits = limits
    }

    public static func isTextBearingRole(_ role: String?) -> Bool {
        guard let role else { return false }
        return [
            "AXTextArea",
            "AXTextField",
            "AXStaticText",
            "AXWebArea",
            "AXDocument",
            "AXPage",
            "AXGroup",
        ].contains(role)
    }

    struct TraversalRoot<Node> {
        let node: Node
        let focusSource: FocusSource
    }

    struct TraversalChild<Node> {
        let node: Node
        let isTextBearing: Bool
        let isVisible: Bool
        let isEnabled: Bool
    }

    struct TraversalExtractionAttempt<Extraction> {
        let extraction: Extraction?
        let attempts: [StrategyAttemptDiagnostic]
    }

    struct TraversalScanResult<Node, Extraction> {
        let extraction: Extraction
        let node: Node
        let focusSource: FocusSource
        let scannedNodeCount: Int
        let scanLimitReached: Bool
    }

    struct TraversalScanAttempt<Node, Extraction> {
        let result: TraversalScanResult<Node, Extraction>?
        let scannedNodeCount: Int
        let scanLimitReached: Bool
        let attempts: [StrategyAttemptDiagnostic]
    }

    static func scanTraversal<Node, Identity: Hashable, Extraction>(
        roots: [TraversalRoot<Node>],
        limits: Limits,
        identity: (Node) -> Identity,
        extract: (Node) -> TraversalExtractionAttempt<Extraction>,
        children: (Node) -> [TraversalChild<Node>],
        parent: (Node) -> Node?
    ) -> TraversalScanAttempt<Node, Extraction> {
        var queue: [(node: Node, focusSource: FocusSource, depth: Int)] = []
        var head = 0
        var visited = Set<Identity>()
        var attempts: [StrategyAttemptDiagnostic] = []
        var scanned = 0

        for root in roots {
            queue.append((root.node, root.focusSource, 0))
        }

        while head < queue.count {
            guard scanned < limits.maxNodes else {
                return TraversalScanAttempt(
                    result: nil,
                    scannedNodeCount: scanned,
                    scanLimitReached: true,
                    attempts: attempts
                )
            }

            let item = queue[head]
            head += 1

            let nodeIdentity = identity(item.node)
            guard !visited.contains(nodeIdentity) else { continue }
            visited.insert(nodeIdentity)
            scanned += 1

            let extractionAttempt = extract(item.node)
            attempts.append(contentsOf: extractionAttempt.attempts)

            if let extraction = extractionAttempt.extraction {
                let result = TraversalScanResult(
                    extraction: extraction,
                    node: item.node,
                    focusSource: item.focusSource,
                    scannedNodeCount: scanned,
                    scanLimitReached: false
                )
                return TraversalScanAttempt(
                    result: result,
                    scannedNodeCount: scanned,
                    scanLimitReached: false,
                    attempts: attempts
                )
            }

            guard item.depth < limits.maxDepth else { continue }

            var textBearingChildren: [TraversalChild<Node>] = []
            var otherChildren: [TraversalChild<Node>] = []

            for child in children(item.node) {
                if child.isTextBearing {
                    textBearingChildren.append(child)
                } else {
                    otherChildren.append(child)
                }
            }

            for child in textBearingChildren where child.isVisible && child.isEnabled {
                queue.append((child.node, item.focusSource, item.depth + 1))
            }
            for child in otherChildren where child.isVisible && child.isEnabled {
                queue.append((child.node, item.focusSource, item.depth + 1))
            }

            if item.depth == 0, let parent = parent(item.node) {
                queue.append((parent, item.focusSource, item.depth + 1))
            }
        }

        return TraversalScanAttempt(
            result: nil,
            scannedNodeCount: scanned,
            scanLimitReached: false,
            attempts: attempts
        )
    }

    public func scan(roots: [FocusRoot]) -> AXTreeScanResult? {
        scanAttempt(roots: roots).result
    }

    public func scanAttempt(roots: [FocusRoot]) -> AXTreeScanAttempt {
        let traversal = Self.scanTraversal(
            roots: roots.map { TraversalRoot(node: $0.element, focusSource: $0.source) },
            limits: limits,
            identity: { CFHashableAXUIElement($0) },
            extract: { element in
                let attempt = extractor.attemptExtraction(from: element)
                return TraversalExtractionAttempt(extraction: attempt.extraction, attempts: attempt.attempts)
            },
            children: { element in
                AXHelpers.copyChildren(element).map { child in
                    TraversalChild(
                        node: child,
                        isTextBearing: Self.isTextBearingRole(AXHelpers.role(child)),
                        isVisible: AXHelpers.isVisible(child),
                        isEnabled: AXHelpers.isEnabled(child)
                    )
                }
            },
            parent: { element in
                AXHelpers.copyValue(element, attribute: kAXParentAttribute as String)
            }
        )

        let result = traversal.result.map { result in
            AXTreeScanResult(
                extraction: result.extraction,
                element: result.node,
                focusSource: result.focusSource,
                scannedNodeCount: result.scannedNodeCount,
                scanLimitReached: result.scanLimitReached
            )
        }

        return AXTreeScanAttempt(
            result: result,
            scannedNodeCount: traversal.scannedNodeCount,
            scanLimitReached: traversal.scanLimitReached,
            attempts: traversal.attempts
        )
    }
}
