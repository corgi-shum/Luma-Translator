import CoreGraphics

enum OriginalTextLayoutPolicy {
    static let expandedLineCount: CGFloat = 7
    static let overflowTolerance: CGFloat = 0.5
    static let textToDividerSpacing: CGFloat = 6
    static let dividerHeight: CGFloat = 1
    static let dividerToTranslationSpacing: CGFloat = 10

    static var verticalOverhead: CGFloat {
        textToDividerSpacing + dividerHeight + dividerToTranslationSpacing
    }

    static func maximumExpandedHeight(lineHeight: CGFloat) -> CGFloat {
        lineHeight * expandedLineCount
    }

    static func shouldScroll(
        isExpanded: Bool,
        fullHeight: CGFloat,
        maximumExpandedHeight: CGFloat
    ) -> Bool {
        isExpanded && fullHeight > maximumExpandedHeight + overflowTolerance
    }

    static func visibleHeight(
        isVisible: Bool,
        isExpanded: Bool,
        fullHeight: CGFloat,
        previewHeight: CGFloat,
        maximumExpandedHeight: CGFloat
    ) -> CGFloat {
        guard isVisible else { return 0 }
        return isExpanded
            ? min(fullHeight, maximumExpandedHeight)
            : previewHeight
    }

    static func supplementalHeight(
        isVisible: Bool,
        visibleTextHeight: CGFloat
    ) -> CGFloat {
        guard isVisible else { return 0 }
        return visibleTextHeight + verticalOverhead
    }
}
