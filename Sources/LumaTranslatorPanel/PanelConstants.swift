import CoreGraphics

public enum PanelConstants {
    public static let width: CGFloat = 420
    public static let initialHeight: CGFloat = 220
    public static let maxHeightCap: CGFloat = 520
    public static let maxVisibleFrameRatio: CGFloat = 0.55
    public static let screenMargin: CGFloat = 12
    public static let mouseOffset: CGFloat = 14
    public static let cornerRadius: CGFloat = 20
    public static let horizontalPadding: CGFloat = 18
    public static let verticalPadding: CGFloat = 16
    public static let actionBarTopSpacing: CGFloat = 3
    public static let actionBarBottomSpacing: CGFloat = 6
    public static let actionBarHeight: CGFloat = 24
    public static let actionBarReservedHeight: CGFloat = max(
        0,
        actionBarTopSpacing + actionBarHeight + actionBarBottomSpacing - verticalPadding
    )
    public static let heightAnimationThreshold: CGFloat = 12
}
