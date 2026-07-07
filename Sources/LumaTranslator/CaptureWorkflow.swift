import AppKit
import Darwin
import LumaTranslatorCore

public enum EnhancedTextCapturePromptDecision: Sendable {
    case enableAndRetry
    case decline
    case cancelled
}

public struct EnhancedTextCapturePromptCopy: Equatable {
    public let title: String
    public let message: String
    public let enableAndRetryButton: String
    public let declineButton: String

    public init(preferredLanguages: [String] = Locale.preferredLanguages) {
        let language = preferredLanguages.first?.lowercased() ?? ""
        let fallbacks = Self.fallbacks(forChinese: language.hasPrefix("zh"))
        title = Self.localized(
            "selection.enhancedTextCapture.prompt.title",
            fallback: fallbacks.title
        )
        message = Self.localized(
            "selection.enhancedTextCapture.prompt.message",
            fallback: fallbacks.message
        )
        enableAndRetryButton = Self.localized(
            "selection.enhancedTextCapture.prompt.enableAndRetry",
            fallback: fallbacks.enableAndRetryButton
        )
        declineButton = Self.localized(
            "selection.enhancedTextCapture.prompt.decline",
            fallback: fallbacks.declineButton
        )
    }

    private static func localized(_ key: String, fallback: String) -> String {
        let value = AppLocalization.string(key)
        return value.isEmpty || value == key ? fallback : value
    }

    private static func fallbacks(forChinese: Bool) -> EnhancedTextCapturePromptCopy {
        if forChinese {
            return EnhancedTextCapturePromptCopy(
                title: "要启用增强文本捕获吗？",
                message: "当前应用未通过辅助功能接口暴露选中文本。启用后，Translator 会在常规捕获失败时临时执行复制操作读取文本。该方式兼容性更好，但可能短暂影响剪贴板内容。",
                enableAndRetryButton: "启用并重试",
                declineButton: "暂不开启"
            )
        }
        return EnhancedTextCapturePromptCopy(
            title: "Enable Enhanced Text Capture?",
            message:
                "The current app does not expose selected text through Accessibility. Translator can temporarily use Copy when regular capture fails. This improves compatibility but may briefly affect clipboard contents.",
            enableAndRetryButton: "Enable and Retry",
            declineButton: "Not Now"
        )
    }

    private init(
        title: String,
        message: String,
        enableAndRetryButton: String,
        declineButton: String
    ) {
        self.title = title
        self.message = message
        self.enableAndRetryButton = enableAndRetryButton
        self.declineButton = declineButton
    }
}

@MainActor
public protocol EnhancedTextCapturePrompting: AnyObject {
    func promptToEnableEnhancedTextCapture() async -> EnhancedTextCapturePromptDecision
}

@MainActor
public final class EnhancedTextCapturePrompt: EnhancedTextCapturePrompting {
    public init() {}

    public func promptToEnableEnhancedTextCapture() async -> EnhancedTextCapturePromptDecision {
        let copy = EnhancedTextCapturePromptCopy()
        let alert = NSAlert()
        alert.messageText = copy.title
        alert.informativeText = copy.message
        alert.addButton(withTitle: copy.enableAndRetryButton)
        alert.addButton(withTitle: copy.declineButton)
        return alert.runModal() == .alertFirstButtonReturn ? .enableAndRetry : .decline
    }
}

public enum CaptureWorkflowOutcome: Equatable {
    case captured(TextCaptureResult)
    case failed(TextCaptureFailureReason)
    case cancelled
    case invalidResult
}

@MainActor
public final class CaptureWorkflow {
    private let textCaptureProvider: any TextCaptureProvider
    private let capturePreferences: any CapturePreferencesReading & CapturePreferencesWriting
    private let enhancedTextCapturePrompt: any EnhancedTextCapturePrompting

    public init(
        textCaptureProvider: any TextCaptureProvider,
        capturePreferences: any CapturePreferencesReading & CapturePreferencesWriting,
        enhancedTextCapturePrompt: any EnhancedTextCapturePrompting
    ) {
        self.textCaptureProvider = textCaptureProvider
        self.capturePreferences = capturePreferences
        self.enhancedTextCapturePrompt = enhancedTextCapturePrompt
    }

    public func capture(
        targetAppPID: pid_t?,
        userTriggered: Bool
    ) async -> CaptureWorkflowOutcome {
        let snapshot = capturePreferences.captureSnapshot()
        let initialResult = await textCaptureProvider.captureSelectedText(
            TextCaptureRequest(
                targetAppPID: targetAppPID,
                allowsClipboardFallback: snapshot.enhancedTextCapture
            )
        )

        if initialResult.text != nil {
            return .captured(initialResult)
        }

        guard let initialFailureReason = initialResult.failureReason else {
            return .invalidResult
        }
        guard userTriggered,
            !snapshot.enhancedTextCapture,
            initialFailureReason == .selectionUnavailable
        else {
            return .failed(initialFailureReason)
        }

        switch await enhancedTextCapturePrompt.promptToEnableEnhancedTextCapture() {
        case .enableAndRetry:
            capturePreferences.setEnhancedTextCapture(true)
            let retryResult = await textCaptureProvider.captureSelectedText(
                TextCaptureRequest(
                    targetAppPID: targetAppPID,
                    allowsClipboardFallback: true
                )
            )
            if retryResult.text != nil {
                return .captured(retryResult)
            }
            guard let retryFailureReason = retryResult.failureReason else {
                return .invalidResult
            }
            return .failed(retryFailureReason)
        case .decline:
            return .failed(initialFailureReason)
        case .cancelled:
            return .cancelled
        }
    }
}
