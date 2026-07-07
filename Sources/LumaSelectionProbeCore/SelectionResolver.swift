import Cocoa
import Foundation
import LumaTranslatorCore

public struct FrontmostAppInfo {
    public let name: String?
    public let bundleID: String?

    static func current() -> FrontmostAppInfo {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return FrontmostAppInfo(name: nil, bundleID: nil)
        }
        return info(for: app)
    }

    static func forTargetPID(_ pid: pid_t?) -> FrontmostAppInfo {
        guard let pid else { return current() }
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            return FrontmostAppInfo(name: nil, bundleID: nil)
        }
        return info(for: app)
    }

    private static func info(for app: NSRunningApplication) -> FrontmostAppInfo {
        return FrontmostAppInfo(
            name: app.localizedName,
            bundleID: app.bundleIdentifier
        )
    }
}

public struct SelectionResolveOptions: Sendable, Equatable {
    public let allowsClipboardFallback: Bool

    public static let `default` = SelectionResolveOptions(allowsClipboardFallback: false)

    public init(allowsClipboardFallback: Bool = false) {
        self.allowsClipboardFallback = allowsClipboardFallback
    }
}

public final class SelectionResolver: @unchecked Sendable {
    private let focusResolver: FocusResolver
    private let scanner: AXTreeScanner
    private let browserTextProvider: (any BrowserTextProvider)?

    public init(
        focusResolver: FocusResolver = FocusResolver(),
        scanner: AXTreeScanner = AXTreeScanner(),
        browserTextProvider: (any BrowserTextProvider)? = nil
    ) {
        self.focusResolver = focusResolver
        self.scanner = scanner
        self.browserTextProvider = browserTextProvider
    }

    public func resolve(
        targetAppPID: pid_t? = nil,
        options: SelectionResolveOptions = .default
    ) async -> SelectionResult {
        let start = CFAbsoluteTimeGetCurrent()
        let appInfo = FrontmostAppInfo.forTargetPID(targetAppPID)

        let hasPermission = PermissionManager.check()
        print("[SelectionResolver] pid=\(targetAppPID ?? 0) app=\(appInfo.name ?? "nil") permission=\(hasPermission)")
        guard hasPermission else {
            let diagnostics = SelectionDiagnostics(failureCategory: .accessibilityPermissionMissing)
            return .failure(
                source: .none,
                message: diagnostics.shortFailureSummary,
                appName: appInfo.name,
                bundleID: appInfo.bundleID,
                durationMs: elapsed(start),
                diagnostics: diagnostics
            )
        }

        // Strategy 0: Browser AppleScript (for browsers only, before AX strategies)
        if let pid = targetAppPID, let browserProvider = browserTextProvider {
            let appInfo = FrontmostAppInfo.forTargetPID(pid)
            if let bundleID = appInfo.bundleID, browserProvider.canHandle(bundleID: bundleID) {
                let startTime = CFAbsoluteTimeGetCurrent()
                if let browserText = await browserProvider.getSelectedText(bundleID: bundleID),
                    !browserText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                {
                    let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
                    print("[SelectionResolver] Strategy0: Browser AppleScript SUCCESS text=\(browserText.prefix(30))")
                    return .success(
                        text: browserText,
                        source: .browserAppleScript,
                        appName: appInfo.name,
                        bundleID: bundleID,
                        role: nil,
                        subrole: nil,
                        focusedElementAttributes: [],
                        parameterizedAttributes: [],
                        focusSource: nil,
                        durationMs: elapsed,
                        diagnostics: nil
                    )
                }
            }
        }

        // Strategy 1: Direct AX extraction (same as Xpop)
        if let targetAppPID, let appElement = AXUIElementCreateApplication(targetAppPID) as AXUIElement? {
            let extractor = AXTextExtractor()
            let focused = AXHelpers.copyElement(appElement, attribute: kAXFocusedUIElementAttribute as String)
            print("[SelectionResolver] Strategy1: appElement=OK focused=\(focused != nil)")
            if let focused, let extraction = extractor.extract(from: focused) {
                print("[SelectionResolver] Strategy1: SUCCESS text=\(extraction.text.prefix(30))")
                return .success(
                    text: extraction.text,
                    source: extraction.source,
                    appName: appInfo.name,
                    bundleID: appInfo.bundleID,
                    role: AXHelpers.role(focused),
                    subrole: AXHelpers.subrole(focused),
                    focusedElementAttributes: AXHelpers.copyAttributeNames(focused),
                    parameterizedAttributes: AXHelpers.copyParameterizedAttributeNames(focused),
                    focusSource: .appLevel,
                    durationMs: elapsed(start)
                )
            }
        }

        // Strategy 2: Tree scanner
        let roots = focusResolver.roots(targetAppPID: targetAppPID)
        print("[SelectionResolver] Strategy2: \(roots.count) roots found")
        let rootDiagnostics = roots.map {
            RootDiagnostic(
                source: $0.diagnosticSource,
                role: AXHelpers.role($0.element),
                subrole: AXHelpers.subrole($0.element)
            )
        }

        let scanAttempt = scanner.scanAttempt(roots: roots)

        if let scanResult = scanAttempt.result {
            let role = AXHelpers.role(scanResult.element)
            let subrole = AXHelpers.subrole(scanResult.element)
            let attrs = AXHelpers.copyAttributeNames(scanResult.element)
            let paramAttrs = AXHelpers.copyParameterizedAttributeNames(scanResult.element)
            let diagnostics = SelectionDiagnostics(
                failureCategory: nil,
                roots: rootDiagnostics,
                attempts: scanAttempt.attempts,
                scannedNodeCount: scanResult.scannedNodeCount,
                scanLimitReached: scanResult.scanLimitReached,
                bestCandidateRole: role,
                bestCandidateSubrole: subrole
            )

            return .success(
                text: scanResult.extraction.text,
                source: scanResult.extraction.source,
                appName: appInfo.name,
                bundleID: appInfo.bundleID,
                role: role,
                subrole: subrole,
                focusedElementAttributes: attrs,
                parameterizedAttributes: paramAttrs,
                focusSource: scanResult.focusSource,
                durationMs: elapsed(start),
                diagnostics: diagnostics
            )
        }

        // Strategy 3: Clipboard fallback (Cmd+C via AX menu)
        if options.allowsClipboardFallback {
            print("[SelectionResolver] Strategy3: trying clipboard fallback for pid=\(targetAppPID ?? 0)")
            if let targetAppPID, let text = await clipboardFallback(targetAppPID: targetAppPID) {
                print("[SelectionResolver] Strategy3: SUCCESS text=\(text.prefix(30))")
                return .success(
                    text: text,
                    source: .clipboardCopy,
                    appName: appInfo.name,
                    bundleID: appInfo.bundleID,
                    role: nil,
                    subrole: nil,
                    focusedElementAttributes: [],
                    parameterizedAttributes: [],
                    durationMs: elapsed(start)
                )
            }
        } else {
            print("[SelectionResolver] Strategy3: clipboard fallback disabled")
        }

        let diagnostics = SelectionDiagnostics(
            failureCategory: Self.failureCategory(for: scanAttempt),
            roots: rootDiagnostics,
            attempts: scanAttempt.attempts,
            scannedNodeCount: scanAttempt.scannedNodeCount,
            scanLimitReached: scanAttempt.scanLimitReached,
            bestCandidateRole: Self.bestCandidateRole(for: scanAttempt)
        )
        return .failure(
            source: .none,
            message: diagnostics.shortFailureSummary,
            appName: appInfo.name,
            bundleID: appInfo.bundleID,
            durationMs: elapsed(start),
            diagnostics: diagnostics
        )
    }

    private func elapsed(_ start: CFAbsoluteTime) -> Double {
        (CFAbsoluteTimeGetCurrent() - start) * 1000
    }

    private func clipboardFallback(targetAppPID: pid_t) async -> String? {
        let appElement = AXUIElementCreateApplication(targetAppPID)
        guard let menuBar: AXUIElement = AXHelpers.copyValue(appElement, attribute: kAXMenuBarAttribute as String)
        else {
            print("[ClipboardFallback] No menuBar found")
            return nil
        }
        print("[ClipboardFallback] menuBar found, searching for Copy item...")

        guard let copyItem = await searchMenuItem(menuBar, titles: Self.copyMenuTitles) else {
            print("[ClipboardFallback] No Copy menu item found")
            return nil
        }
        print("[ClipboardFallback] Copy menu item found, clicking...")

        let pasteboard = NSPasteboard.general

        // Save current clipboard
        let savedItems: [[(NSPasteboard.PasteboardType, Data)]]? = pasteboard.pasteboardItems?.map { item in
            item.types.compactMap { type in
                guard let data = item.data(forType: type) else { return nil }
                return (type, data)
            }
        }

        let oldCount = pasteboard.changeCount
        let status = AXUIElementPerformAction(copyItem, kAXPressAction as CFString)
        guard status == .success else { return nil }

        try? await Task.sleep(nanoseconds: 100_000_000)
        guard pasteboard.changeCount != oldCount else {
            restoreClipboard(pasteboard, savedItems: savedItems ?? [])
            return nil
        }

        let result = pasteboard.string(forType: .string)

        // Restore clipboard immediately
        restoreClipboard(pasteboard, savedItems: savedItems ?? [])

        return result
    }

    private func restoreClipboard(_ pasteboard: NSPasteboard, savedItems: [[(NSPasteboard.PasteboardType, Data)]]) {
        pasteboard.clearContents()
        guard !savedItems.isEmpty else { return }
        for itemData in savedItems {
            let item = NSPasteboardItem()
            for (type, data) in itemData {
                item.setData(data, forType: type)
            }
            pasteboard.writeObjects([item])
        }
    }

    private func searchMenuItem(_ element: AXUIElement, titles: Set<String>) async -> AXUIElement? {
        var queue: [AXUIElement] = [element]
        var head = 0
        while head < queue.count {
            let current = queue[head]
            head += 1

            var titleRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(current, kAXTitleAttribute as CFString, &titleRef) == .success,
                let title = titleRef as? String, titles.contains(title)
            {
                var enabledRef: CFTypeRef?
                let isEnabled =
                    AXUIElementCopyAttributeValue(current, kAXEnabledAttribute as CFString, &enabledRef) == .success
                    && (enabledRef as? Bool ?? false)
                if isEnabled { return current }
            }

            var childrenRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(current, kAXChildrenAttribute as CFString, &childrenRef) == .success,
                let children = childrenRef as? [AXUIElement]
            {
                queue.append(contentsOf: children)
            }
        }
        return nil
    }

    private static let copyMenuTitles: Set<String> = [
        "Copy", "拷贝", "复制", "拷貝", "複製",
        "コピー", "복사", "Copier", "Copiar", "Copia", "Kopieren", "Копировать",
    ]

    static func failureCategory(for scanAttempt: AXTreeScanAttempt) -> SelectionFailureCategory {
        if scanAttempt.scanLimitReached {
            return .scanLimitReached
        }

        let attempts = scanAttempt.attempts
        guard !attempts.isEmpty else {
            return .selectionNotFoundInTree
        }

        if attempts.contains(where: {
            $0.strategy == .selectedTextMarkerRange && $0.outcome == .conversionFailed
        }) {
            return .textMarkerRangeConversionFailed
        }

        if attempts.contains(where: { $0.outcome == .empty }) {
            return .selectionRangeEmpty
        }

        if attempts.contains(where: { $0.outcome == .axError }) {
            return .selectionNotFoundInTree
        }

        let unsupportedAttempts = attempts.filter { $0.outcome == .unsupported }
        let unsupportedCount = unsupportedAttempts.count
        guard unsupportedCount > 0 else {
            return .axSelectionNotExposedByApp
        }

        if unsupportedAttempts.allSatisfy({ $0.strategy == .selectedTextMarkerRange }) {
            return .textMarkerRangeUnsupported
        }

        if unsupportedCount == attempts.count || unsupportedCount * 2 > attempts.count {
            return .selectionAttributesUnsupported
        }

        return .axSelectionNotExposedByApp
    }

    static func bestCandidateRole(for scanAttempt: AXTreeScanAttempt) -> String? {
        scanAttempt.attempts.last(where: { $0.role != nil })?.role
    }
}
