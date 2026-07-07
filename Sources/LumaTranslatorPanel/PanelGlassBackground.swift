import AppKit
import SwiftUI

public struct PanelGlassBackground: View {
    private let cornerRadius: CGFloat
    private let material: NSVisualEffectView.Material
    private let opacity: CGFloat

    public init(
        cornerRadius: CGFloat = PanelConstants.cornerRadius,
        material: NSVisualEffectView.Material = .menu,
        opacity: CGFloat = 1
    ) {
        self.cornerRadius = cornerRadius
        self.material = material
        self.opacity = PanelAppearanceSettings.opacity(opacity)
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.clear)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.separator.opacity(0.35), lineWidth: 0.5)
            }
            .background {
                VisualEffectBackground(cornerRadius: cornerRadius, material: material, opacity: opacity)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
    }
}

private struct VisualEffectBackground: NSViewRepresentable {
    let cornerRadius: CGFloat
    let material: NSVisualEffectView.Material
    let opacity: CGFloat

    func makeNSView(context: Context) -> NSView {
        let view = RuntimeGlassViewFactory.makeBackgroundView(material: material)
        view.wantsLayer = true
        view.alphaValue = opacity
        view.layer?.cornerRadius = cornerRadius
        view.layer?.masksToBounds = true
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        nsView.alphaValue = opacity
        nsView.layer?.cornerRadius = cornerRadius
        if let visualEffectView = nsView as? NSVisualEffectView {
            visualEffectView.material = material
            visualEffectView.state = .active
        }
    }
}

@MainActor
private enum RuntimeGlassViewFactory {
    static func makeBackgroundView(material: NSVisualEffectView.Material) -> NSView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
}
