import SwiftUI
import LumaTranslatorCore

struct OperationErrorPopoverView: View {
    let error: AppOperationErrorPresentation
    let languageManager: LanguageManager
    let onAction: (AppOperationErrorAction) -> Void
    let onClose: () -> Void

    private var title: String {
        AppLocalization.string(error.titleKey, languageManager: languageManager)
    }

    private var message: String {
        AppLocalization.string(error.messageKey, languageManager: languageManager)
    }

    private var actionTitle: String? {
        guard let action = error.action else {
            return nil
        }

        switch action {
        case .openAccessibilitySettings:
            return AppLocalization.string(
                "operationError.action.openAccessibilitySettings", languageManager: languageManager)
        case .openModelSettings:
            return AppLocalization.string("operationError.action.openModelSettings", languageManager: languageManager)
        }
    }

    private var symbolColor: Color {
        switch error.severity {
        case .info:
            return .accentColor
        case .warning:
            return .orange
        }
    }

    private var preferredWidth: CGFloat {
        error.action == nil ? 272 : 304
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: error.symbolName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(symbolColor)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)

                if let action = error.action, let actionTitle {
                    HStack(spacing: 8) {
                        Button(actionTitle) {
                            onAction(action)
                        }
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)

                        Button(
                            AppLocalization.string("operationError.action.close", languageManager: languageManager),
                            action: onClose
                        )
                        .controlSize(.small)
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(14)
        .frame(width: preferredWidth, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

#Preview("Info") {
    OperationErrorPopoverView(
        error: .noSelection,
        languageManager: .shared,
        onAction: { _ in },
        onClose: {}
    )
}

#Preview("Action") {
    OperationErrorPopoverView(
        error: .accessibilityPermissionMissing,
        languageManager: .shared,
        onAction: { _ in },
        onClose: {}
    )
}
