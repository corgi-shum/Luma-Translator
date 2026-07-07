import SwiftUI

struct BreathingLoadingIndicator: View {
    nonisolated static let baseDiameter: CGFloat = 12
    nonisolated static let expandedScale: CGFloat = 1.05
    nonisolated static let collapsedScale: CGFloat = 0.8
    nonisolated static let animationDuration: TimeInterval = 0.85
    nonisolated static let expandedShadowRadius: CGFloat = 4
    nonisolated static let collapsedShadowRadius: CGFloat = 2
    nonisolated static let leadingVisualInset: CGFloat = 5
    nonisolated static let topVisualInset: CGFloat = 5

    @State private var isExpanded = false

    var body: some View {
        Circle()
            .fill(Color.black)
            .frame(width: Self.baseDiameter, height: Self.baseDiameter)
            .scaleEffect(isExpanded ? Self.expandedScale : Self.collapsedScale)
            .opacity(isExpanded ? 1.0 : 0.45)
            .shadow(
                color: .black.opacity(0.18), radius: isExpanded ? Self.expandedShadowRadius : Self.collapsedShadowRadius
            )
            .animation(
                .easeInOut(duration: Self.animationDuration).repeatForever(autoreverses: true),
                value: isExpanded
            )
            .onAppear {
                isExpanded = true
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    BreathingLoadingIndicator()
        .padding(40)
}
