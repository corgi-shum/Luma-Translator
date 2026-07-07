import XCTest
import ApplicationServices
@testable import LumaSelectionProbeCore

final class AXTreeScannerTests: XCTestCase {
    func testTextBearingRolesArePreferred() {
        XCTAssertTrue(AXTreeScanner.isTextBearingRole("AXWebArea"))
        XCTAssertTrue(AXTreeScanner.isTextBearingRole("AXTextArea"))
        XCTAssertTrue(AXTreeScanner.isTextBearingRole("AXStaticText"))
        XCTAssertTrue(AXTreeScanner.isTextBearingRole("AXDocument"))
        XCTAssertFalse(AXTreeScanner.isTextBearingRole("AXButton"))
    }

    func testDefaultLimitsMatchDesign() {
        let limits = AXTreeScanner.Limits.default
        XCTAssertEqual(limits.maxNodes, 1000)
        XCTAssertEqual(limits.maxDepth, 12)
    }

    func testLimitsCanBeConstructedPublicly() {
        let limits = AXTreeScanner.Limits(maxNodes: 7, maxDepth: 3)
        XCTAssertEqual(limits.maxNodes, 7)
        XCTAssertEqual(limits.maxDepth, 3)
    }

    func testScanAttemptReportsLimitReached() {
        let scanner = AXTreeScanner(limits: AXTreeScanner.Limits(maxNodes: 0, maxDepth: 0))
        let root = FocusRoot(
            element: AXUIElementCreateSystemWide(),
            source: .systemWide,
            diagnosticSource: .systemWideFocusedElement
        )

        let attempt = scanner.scanAttempt(roots: [root])

        XCTAssertNil(attempt.result)
        XCTAssertEqual(attempt.scannedNodeCount, 0)
        XCTAssertTrue(attempt.scanLimitReached)
        XCTAssertTrue(attempt.attempts.isEmpty)
    }

    func testScanAttemptPreservesFailedExtractionAttemptsWhenQueueExhausts() {
        let scanner = AXTreeScanner(limits: AXTreeScanner.Limits(maxNodes: 1, maxDepth: 0))
        let root = FocusRoot(
            element: AXUIElementCreateSystemWide(),
            source: .systemWide,
            diagnosticSource: .systemWideFocusedElement
        )

        let attempt = scanner.scanAttempt(roots: [root])

        XCTAssertNil(attempt.result)
        XCTAssertEqual(attempt.scannedNodeCount, 1)
        XCTAssertFalse(attempt.scanLimitReached)
        XCTAssertFalse(attempt.attempts.isEmpty)
    }

    func testTraversalHelperUsesBreadthFirstOrder() {
        let graph = [
            "root": [child("a"), child("b")],
            "a": [child("a1")],
            "b": [child("target")],
        ]

        let attempt = scanFixture(graph: graph, target: "target")

        XCTAssertEqual(attempt.result?.extraction, "target")
        XCTAssertEqual(attempt.attempts.map(\.attribute), ["root", "a", "b", "a1", "target"])
    }

    func testTraversalHelperStablyPrioritizesTextBearingChildren() {
        let graph = [
            "root": [
                child("plain-1"),
                child("text-1", isTextBearing: true),
                child("plain-2"),
                child("text-2", isTextBearing: true),
            ]
        ]

        let attempt = scanFixture(graph: graph)

        XCTAssertEqual(attempt.attempts.map(\.attribute), ["root", "text-1", "text-2", "plain-1", "plain-2"])
    }

    func testTraversalHelperHonorsMaxDepth() {
        let graph = ["root": [child("target")]]

        let attempt = scanFixture(
            graph: graph,
            target: "target",
            limits: AXTreeScanner.Limits(maxNodes: 10, maxDepth: 0)
        )

        XCTAssertNil(attempt.result)
        XCTAssertEqual(attempt.scannedNodeCount, 1)
        XCTAssertEqual(attempt.attempts.map(\.attribute), ["root"])
    }

    func testTraversalHelperReportsMaxNodesAfterPartialTraversal() {
        let graph = ["root": [child("a"), child("b")]]

        let attempt = scanFixture(
            graph: graph,
            limits: AXTreeScanner.Limits(maxNodes: 2, maxDepth: 2)
        )

        XCTAssertNil(attempt.result)
        XCTAssertEqual(attempt.scannedNodeCount, 2)
        XCTAssertTrue(attempt.scanLimitReached)
        XCTAssertEqual(attempt.attempts.map(\.attribute), ["root", "a"])
    }

    func testTraversalHelperSuppressesDuplicates() {
        let graph = ["root": [child("a"), child("b"), child("a")]]

        let attempt = scanFixture(graph: graph)

        XCTAssertNil(attempt.result)
        XCTAssertEqual(attempt.scannedNodeCount, 3)
        XCTAssertEqual(attempt.attempts.map(\.attribute), ["root", "a", "b"])
    }

    func testTraversalHelperAggregatesAttemptsAcrossScannedNodes() {
        let graph = ["root": [child("a")]]

        let attempt = scanFixture(graph: graph, attemptCountPerNode: 2)

        XCTAssertNil(attempt.result)
        XCTAssertEqual(attempt.attempts.map(\.attribute), ["root-1", "root-2", "a-1", "a-2"])
    }

    private func scanFixture(
        graph: [String: [AXTreeScanner.TraversalChild<String>]],
        target: String? = nil,
        limits: AXTreeScanner.Limits = AXTreeScanner.Limits(maxNodes: 100, maxDepth: 10),
        attemptCountPerNode: Int = 1
    ) -> AXTreeScanner.TraversalScanAttempt<String, String> {
        AXTreeScanner.scanTraversal(
            roots: [AXTreeScanner.TraversalRoot(node: "root", focusSource: .systemWide)],
            limits: limits,
            identity: { $0 },
            extract: { node in
                let diagnostics = (1...attemptCountPerNode).map { index in
                    let attribute = attemptCountPerNode == 1 ? node : "\(node)-\(index)"
                    return self.attempt(node: attribute)
                }
                return AXTreeScanner.TraversalExtractionAttempt(
                    extraction: node == target ? node : nil,
                    attempts: diagnostics
                )
            },
            children: { node in graph[node] ?? [] },
            parent: { _ in nil }
        )
    }

    private func child(_ node: String, isTextBearing: Bool = false) -> AXTreeScanner.TraversalChild<String> {
        AXTreeScanner.TraversalChild(
            node: node,
            isTextBearing: isTextBearing,
            isVisible: true,
            isEnabled: true
        )
    }

    private func attempt(node: String) -> StrategyAttemptDiagnostic {
        StrategyAttemptDiagnostic(
            strategy: .selectedText,
            role: nil,
            attribute: node,
            outcome: .unsupported
        )
    }
}
