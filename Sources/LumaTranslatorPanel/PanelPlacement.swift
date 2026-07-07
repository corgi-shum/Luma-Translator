import CoreGraphics

public enum PanelPlacement {
    public static func frame(
        near mouse: CGPoint,
        size: CGSize,
        visibleFrame: CGRect,
        offset: CGFloat = PanelConstants.mouseOffset,
        margin: CGFloat = PanelConstants.screenMargin
    ) -> CGRect {
        let fittingSize = CGSize(
            width: Swift.min(size.width, Swift.max(0, visibleFrame.width - margin * 2)),
            height: Swift.min(size.height, Swift.max(0, visibleFrame.height - margin * 2))
        )
        let rightX = mouse.x + offset
        let leftX = mouse.x - fittingSize.width - offset
        let lowerY = mouse.y - fittingSize.height - offset
        let upperY = mouse.y + offset

        var origin = CGPoint(
            x: rightX + fittingSize.width <= visibleFrame.maxX - margin ? rightX : leftX,
            y: lowerY >= visibleFrame.minY + margin ? lowerY : upperY
        )

        origin.x = clamp(
            origin.x,
            min: visibleFrame.minX + margin,
            max: visibleFrame.maxX - margin - fittingSize.width
        )
        origin.y = clamp(
            origin.y,
            min: visibleFrame.minY + margin,
            max: visibleFrame.maxY - margin - fittingSize.height
        )

        return CGRect(origin: origin, size: fittingSize)
    }

    public static func menuBarFrame(
        size: CGSize,
        visibleFrame: CGRect,
        margin: CGFloat = PanelConstants.screenMargin
    ) -> CGRect {
        let horizontalMargin = Swift.min(margin, visibleFrame.width / 2)
        let verticalMargin = Swift.min(margin, visibleFrame.height / 2)
        let fittingSize = CGSize(
            width: Swift.min(size.width, Swift.max(0, visibleFrame.width - horizontalMargin * 2)),
            height: Swift.min(size.height, Swift.max(0, visibleFrame.height - verticalMargin * 2))
        )
        let origin = CGPoint(
            x: visibleFrame.maxX - horizontalMargin - fittingSize.width,
            y: visibleFrame.maxY - verticalMargin - fittingSize.height
        )

        return CGRect(origin: origin, size: fittingSize)
    }

    public static func maxHeight(for visibleFrame: CGRect) -> CGFloat {
        min(visibleFrame.height * PanelConstants.maxVisibleFrameRatio, PanelConstants.maxHeightCap)
    }

    private static func clamp(_ value: CGFloat, min minValue: CGFloat, max maxValue: CGFloat) -> CGFloat {
        guard minValue <= maxValue else { return minValue }
        return Swift.min(Swift.max(value, minValue), maxValue)
    }
}
