import AppKit
import SwiftUI

struct AccessibilityStepView: View {
    let permissionState: OnboardingPermissionState
    let language: String
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(localized("onboarding.accessibility.title"))
                .font(.title2.weight(.semibold))

            Text(localized("onboarding.accessibility.body"))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            permissionPath
                .font(.callout)
                .padding(16)
                .framedInstructionSurface()

            HStack(spacing: 8) {
                Image(systemName: statusSymbol)
                    .foregroundStyle(statusColor)
                    .accessibilityHidden(true)
                Text(statusText)
                    .font(.callout.weight(.medium))
            }
            .accessibilityElement(children: .combine)

            Button(actionTitle, action: openSettings)
                .disabled(permissionState == .granted)

            if permissionState == .openFailed {
                Label(
                    localized("onboarding.accessibility.error.openFailed"),
                    systemImage: "exclamationmark.triangle"
                )
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 480, alignment: .leading)
        .onChange(of: permissionState) { oldState, newState in
            guard oldState != .granted, newState == .granted else { return }
            NSAccessibility.post(
                element: NSApplication.shared,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: statusText,
                    .priority: NSAccessibilityPriorityLevel.high.rawValue,
                ]
            )
        }
    }

    private var permissionPath: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                pathItem("gear", "onboarding.accessibility.path.systemSettings")
                pathSeparator("chevron.right")
                pathItem("hand.raised", "onboarding.accessibility.path.privacy")
                pathSeparator("chevron.right")
                pathItem("accessibility", "onboarding.accessibility.path.accessibility")
            }
            .lineLimit(1)

            VStack(alignment: .leading, spacing: 10) {
                pathItem("gear", "onboarding.accessibility.path.systemSettings")
                pathItem("hand.raised", "onboarding.accessibility.path.privacy")
                pathItem("accessibility", "onboarding.accessibility.path.accessibility")
            }
        }
    }

    private func pathItem(_ symbol: String, _ key: String) -> some View {
        Label(localized(key), systemImage: symbol)
            .labelStyle(.titleAndIcon)
    }

    private func pathSeparator(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .accessibilityHidden(true)
    }

    private var statusText: String {
        switch permissionState {
        case .notGranted, .openFailed:
            localized("onboarding.accessibility.status.required")
        case .waiting:
            localized("onboarding.accessibility.status.waiting")
        case .granted:
            localized("onboarding.accessibility.status.granted")
        }
    }

    private var statusSymbol: String {
        switch permissionState {
        case .notGranted, .openFailed:
            "lock.circle"
        case .waiting:
            "clock"
        case .granted:
            "checkmark.circle.fill"
        }
    }

    private var statusColor: Color {
        permissionState == .granted ? .green : .secondary
    }

    private var actionTitle: String {
        permissionState == .openFailed
            ? localized("onboarding.accessibility.retry")
            : localized("onboarding.accessibility.openSettings")
    }

    private func localized(_ key: String) -> String {
        OnboardingLocalization.string(key, language: language)
    }
}
