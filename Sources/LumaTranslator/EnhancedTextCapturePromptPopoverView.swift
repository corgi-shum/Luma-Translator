import SwiftUI
import LumaTranslatorAppCore

struct EnhancedTextCapturePromptPopoverView: View {
    let copy: EnhancedTextCapturePromptCopy
    let onEnableAndRetry: () -> Void
    let onDecline: () -> Void

    private let preferredWidth: CGFloat = 336

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "doc.on.clipboard.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 8) {
                Text(copy.title)
                    .font(.headline)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text(copy.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button(copy.enableAndRetryButton, action: onEnableAndRetry)
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)

                    Button(copy.declineButton, action: onDecline)
                        .controlSize(.small)
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(width: preferredWidth, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

#Preview("Enhanced Capture Prompt") {
    EnhancedTextCapturePromptPopoverView(
        copy: EnhancedTextCapturePromptCopy(preferredLanguages: ["en-US"]),
        onEnableAndRetry: {},
        onDecline: {}
    )
}
