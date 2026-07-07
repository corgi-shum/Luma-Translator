import CoreGraphics

public struct StreamingLayoutMetrics: Equatable {
    public static let defaultFontSize: CGFloat = 15
    public static let defaultLineSpacing: CGFloat = 4

    public var fontSize: CGFloat = Self.defaultFontSize
    public var lineSpacing: CGFloat = Self.defaultLineSpacing
    public var lineHeight: CGFloat = 22
    public var textWidth: CGFloat
    public var verticalPadding: CGFloat = PanelConstants.verticalPadding

    public var rowReservationStep: CGFloat {
        lineHeight
    }

    public init(
        fontSize: CGFloat = Self.defaultFontSize,
        lineSpacing: CGFloat = Self.defaultLineSpacing,
        lineHeight: CGFloat = 22,
        textWidth: CGFloat,
        verticalPadding: CGFloat = PanelConstants.verticalPadding
    ) {
        self.fontSize = fontSize
        self.lineSpacing = lineSpacing
        self.lineHeight = lineHeight
        self.textWidth = textWidth
        self.verticalPadding = verticalPadding
    }
}
