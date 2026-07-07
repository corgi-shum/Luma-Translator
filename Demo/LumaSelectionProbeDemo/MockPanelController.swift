import Cocoa
import LumaSelectionProbeCore

@MainActor
final class MockPanelController {

    static let shared = MockPanelController()

    private var panel: NSPanel?
    private var escapeMonitor: Any?
    private var statusLabel: NSTextField!
    private var sourceLabel: NSTextField!
    private var durationLabel: NSTextField!
    private var focusSourceLabel: NSTextField!
    private var appNameLabel: NSTextField!
    private var bundleIDLabel: NSTextField!
    private var roleLabel: NSTextField!
    private var subroleLabel: NSTextField!
    private var textView: NSTextView!
    private var errorLabel: NSTextField!
    private var attrsLabel: NSTextField!
    private var paramAttrsLabel: NSTextField!
    private var permissionView: NSView?

    func show(result: SelectionResult) {
        if panel == nil {
            createPanel()
        }
        hidePermissionView()
        updateContent(result: result)
        startEscapeMonitor()
        panel?.orderFront(nil)
    }

    func showPermissionRequired() {
        if panel == nil {
            createPanel()
        }
        showPermissionView()
        startEscapeMonitor()
        panel?.orderFront(nil)
    }

    func hide() {
        stopEscapeMonitor()
        panel?.orderOut(nil)
    }

    private func startEscapeMonitor() {
        guard escapeMonitor == nil else { return }
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {  // Escape
                self?.hide()
                return nil
            }
            return event
        }
    }

    private func stopEscapeMonitor() {
        if let monitor = escapeMonitor {
            NSEvent.removeMonitor(monitor)
            escapeMonitor = nil
        }
    }

    // MARK: - Panel creation

    private func createPanel() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 380),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "SelectionProbe"
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.center()

        let contentView = NSView(frame: panel.contentView!.bounds)
        contentView.autoresizingMask = [.width, .height]
        panel.contentView = contentView

        buildLabels(in: contentView)
        buildTextView(in: contentView)
        buildPermissionView(in: contentView)

        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func buildLabels(in container: NSView) {
        let padding: CGFloat = 16
        let labelWidth: CGFloat = 100
        var y: CGFloat = container.bounds.height - 36

        func addRow(label: String, in container: NSView, y: CGFloat) -> NSTextField {
            let titleLabel = NSTextField(labelWithString: label)
            titleLabel.frame = NSRect(x: padding, y: y, width: labelWidth, height: 18)
            titleLabel.font = .boldSystemFont(ofSize: 12)
            titleLabel.textColor = .secondaryLabelColor
            titleLabel.autoresizingMask = [.maxYMargin]
            container.addSubview(titleLabel)

            let valueLabel = NSTextField(labelWithString: "")
            valueLabel.frame = NSRect(x: padding + labelWidth + 8, y: y, width: 280, height: 18)
            valueLabel.font = .systemFont(ofSize: 12)
            valueLabel.lineBreakMode = .byTruncatingTail
            valueLabel.autoresizingMask = [.maxYMargin]
            container.addSubview(valueLabel)

            return valueLabel
        }

        statusLabel = addRow(label: "Status:", in: container, y: y); y -= 22
        sourceLabel = addRow(label: "Source:", in: container, y: y); y -= 22
        durationLabel = addRow(label: "Duration:", in: container, y: y); y -= 22
        focusSourceLabel = addRow(label: "Focus Source:", in: container, y: y); y -= 22
        appNameLabel = addRow(label: "App:", in: container, y: y); y -= 22
        bundleIDLabel = addRow(label: "Bundle ID:", in: container, y: y); y -= 22
        roleLabel = addRow(label: "AX Role:", in: container, y: y); y -= 22
        subroleLabel = addRow(label: "AX Subrole:", in: container, y: y); y -= 22

        // Separator
        y -= 6
        let separator = NSBox(frame: NSRect(x: padding, y: y, width: container.bounds.width - padding * 2, height: 1))
        separator.boxType = .separator
        separator.autoresizingMask = [.maxYMargin, .width]
        container.addSubview(separator)
        y -= 14

        // "Selected Text:" label
        let textTitle = NSTextField(labelWithString: "Selected Text:")
        textTitle.frame = NSRect(x: padding, y: y, width: 120, height: 18)
        textTitle.font = .boldSystemFont(ofSize: 12)
        textTitle.textColor = .secondaryLabelColor
        textTitle.autoresizingMask = [.maxYMargin]
        container.addSubview(textTitle)
        y -= 8

        // Store y for text view positioning
        container.setAssociatedObject("textViewTop", value: y)
    }

    private func buildTextView(in container: NSView) {
        guard let topY = container.associatedObject("textViewTop") as? CGFloat else { return }
        let padding: CGFloat = 16
        let bottomInfoHeight: CGFloat = 100
        let scrollViewHeight = topY - bottomInfoHeight - padding

        let scrollView = NSScrollView(
            frame: NSRect(
                x: padding,
                y: bottomInfoHeight,
                width: container.bounds.width - padding * 2,
                height: scrollViewHeight
            ))
        scrollView.autoresizingMask = [.width, .height]
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        container.addSubview(scrollView)

        let textView = NSTextView(frame: scrollView.bounds)
        textView.isEditable = false
        textView.isSelectable = true
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.autoresizingMask = [.width]
        scrollView.documentView = textView
        self.textView = textView

        // Bottom labels
        let labelWidth: CGFloat = 100
        var y: CGFloat = bottomInfoHeight - 22

        func addBottomRow(label: String, y: CGFloat) -> NSTextField {
            let titleLabel = NSTextField(labelWithString: label)
            titleLabel.frame = NSRect(x: padding, y: y, width: labelWidth, height: 18)
            titleLabel.font = .boldSystemFont(ofSize: 11)
            titleLabel.textColor = .secondaryLabelColor
            container.addSubview(titleLabel)

            let valueLabel = NSTextField(labelWithString: "")
            valueLabel.frame = NSRect(x: padding + labelWidth + 8, y: y, width: 280, height: 18)
            valueLabel.font = .systemFont(ofSize: 11)
            valueLabel.lineBreakMode = .byTruncatingTail
            container.addSubview(valueLabel)

            return valueLabel
        }

        errorLabel = addBottomRow(label: "Error:", y: y); y -= 18
        attrsLabel = addBottomRow(label: "Attributes:", y: y); y -= 18
        paramAttrsLabel = addBottomRow(label: "Param Attrs:", y: y)
    }

    private func updateContent(result: SelectionResult) {
        statusLabel.stringValue = result.success ? "Success" : "Failed"
        statusLabel.textColor = result.success ? .systemGreen : .systemRed
        sourceLabel.stringValue = result.source.rawValue
        durationLabel.stringValue = String(format: "%.1f ms", result.durationMs)
        focusSourceLabel.stringValue = result.focusSource?.rawValue ?? "(null)"
        appNameLabel.stringValue = result.appName ?? "(null)"
        bundleIDLabel.stringValue = result.bundleID ?? "(null)"
        roleLabel.stringValue = result.role ?? "(null)"
        subroleLabel.stringValue = result.subrole ?? "(null)"

        textView.string = result.text ?? "(no text)"

        if let diagnostics = result.diagnostics, !result.success {
            errorLabel.stringValue = diagnostics.shortFailureSummary
        } else {
            errorLabel.stringValue = result.errorMessage ?? "(none)"
        }
        errorLabel.textColor = result.errorMessage != nil ? .systemRed : .secondaryLabelColor
        attrsLabel.stringValue =
            result.focusedElementAttributes.isEmpty ? "(none)" : result.focusedElementAttributes.joined(separator: ", ")
        paramAttrsLabel.stringValue =
            result.parameterizedAttributes.isEmpty ? "(none)" : result.parameterizedAttributes.joined(separator: ", ")

        // Log to stderr
        FileHandle.standardError.write((result.debugLogLine + "\n").data(using: .utf8)!)
    }

    // MARK: - Permission view

    private func buildPermissionView(in container: NSView) {
        let view = NSView(frame: container.bounds)
        view.autoresizingMask = [.width, .height]
        view.isHidden = true
        container.addSubview(view)

        let label = NSTextField(
            wrappingLabelWithString:
                "Accessibility permission is required.\n\nPlease enable:\nSystem Settings → Privacy & Security → Accessibility → SelectionProbe"
        )
        label.frame = NSRect(x: 40, y: 100, width: container.bounds.width - 80, height: 120)
        label.font = .systemFont(ofSize: 13)
        label.alignment = .center
        label.autoresizingMask = [.maxXMargin, .minXMargin, .maxYMargin]
        view.addSubview(label)

        let button = NSButton(title: "Open System Settings", target: self, action: #selector(openSettingsTapped))
        button.frame = NSRect(x: (container.bounds.width - 200) / 2, y: 60, width: 200, height: 32)
        button.bezelStyle = .rounded
        button.autoresizingMask = [.maxXMargin, .minXMargin, .maxYMargin]
        view.addSubview(button)

        self.permissionView = view
    }

    private func showPermissionView() {
        permissionView?.isHidden = false
    }

    private func hidePermissionView() {
        permissionView?.isHidden = true
    }

    @objc private func openSettingsTapped() {
        PermissionManager.openSystemSettings()
    }
}

// MARK: - NSView associated object helper

nonisolated(unsafe) private var associatedObjectKey: UInt8 = 0

extension NSView {
    func setAssociatedObject(_ key: String, value: Any) {
        var dict = objc_getAssociatedObject(self, &associatedObjectKey) as? [String: Any] ?? [:]
        dict[key] = value
        objc_setAssociatedObject(self, &associatedObjectKey, dict, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }

    func associatedObject(_ key: String) -> Any? {
        (objc_getAssociatedObject(self, &associatedObjectKey) as? [String: Any])?[key]
    }
}
