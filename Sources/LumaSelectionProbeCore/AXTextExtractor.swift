import ApplicationServices
import Foundation

public struct AXTextExtraction {
    public let text: String
    public let source: SelectionSource
    public let attempts: [StrategyAttemptDiagnostic]
}

public struct AXTextExtractionAttempt {
    public let extraction: AXTextExtraction?
    public let attempts: [StrategyAttemptDiagnostic]
}

public final class AXTextExtractor {
    public static let strategyOrder: [ExtractionStrategy] = [
        .selectedText,
        .selectedRangeStringForRange,
        .selectedRangeValue,
        .selectedTextMarkerRange,
    ]

    public init() {}

    public static func normalizedSelection(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public func extract(from element: AXUIElement) -> AXTextExtraction? {
        attemptExtraction(from: element).extraction
    }

    public func attemptExtraction(from element: AXUIElement) -> AXTextExtractionAttempt {
        var attempts: [StrategyAttemptDiagnostic] = []
        let role = AXHelpers.role(element)

        if let text = selectedText(from: element, role: role, attempts: &attempts) {
            return AXTextExtractionAttempt(
                extraction: AXTextExtraction(text: text, source: .axSelectedText, attempts: attempts),
                attempts: attempts
            )
        }
        if let text = selectedRangeStringForRange(from: element, role: role, attempts: &attempts) {
            return AXTextExtractionAttempt(
                extraction: AXTextExtraction(text: text, source: .axSelectedRangeStringForRange, attempts: attempts),
                attempts: attempts
            )
        }
        if let text = selectedRangeValue(from: element, role: role, attempts: &attempts) {
            return AXTextExtractionAttempt(
                extraction: AXTextExtraction(text: text, source: .axSelectedRangeValue, attempts: attempts),
                attempts: attempts
            )
        }
        if let text = selectedTextMarkerRange(from: element, role: role, attempts: &attempts) {
            return AXTextExtractionAttempt(
                extraction: AXTextExtraction(text: text, source: .axTextMarkerRange, attempts: attempts),
                attempts: attempts
            )
        }

        return AXTextExtractionAttempt(extraction: nil, attempts: attempts)
    }

    private func selectedText(
        from element: AXUIElement,
        role: String?,
        attempts: inout [StrategyAttemptDiagnostic]
    ) -> String? {
        let result: AXReadResult<String> = AXHelpers.readValue(element, attribute: kAXSelectedTextAttribute as String)
        let text = Self.normalizedSelection(result.value)
        attempts.append(
            StrategyAttemptDiagnostic(
                strategy: .selectedText,
                role: role,
                attribute: kAXSelectedTextAttribute as String,
                outcome: text == nil ? outcome(for: result.error) : .success
            )
        )
        return text
    }

    private func selectedRangeStringForRange(
        from element: AXUIElement,
        role: String?,
        attempts: inout [StrategyAttemptDiagnostic]
    ) -> String? {
        let rangeResult = AXHelpers.readRawValue(element, attribute: kAXSelectedTextRangeAttribute as String)
        guard let rangeValue = rangeResult.value else {
            attempts.append(
                StrategyAttemptDiagnostic(
                    strategy: .selectedRangeStringForRange,
                    role: role,
                    attribute: kAXSelectedTextRangeAttribute as String,
                    outcome: outcome(for: rangeResult.error)
                )
            )
            return nil
        }
        let result = AXHelpers.readParameterizedString(
            element,
            attribute: kAXStringForRangeParameterizedAttribute as String,
            parameter: rangeValue
        )
        let text = Self.normalizedSelection(result.value)
        attempts.append(
            StrategyAttemptDiagnostic(
                strategy: .selectedRangeStringForRange,
                role: role,
                attribute: kAXStringForRangeParameterizedAttribute as String,
                outcome: text == nil ? outcome(for: result.error) : .success
            )
        )
        return text
    }

    private func selectedRangeValue(
        from element: AXUIElement,
        role: String?,
        attempts: inout [StrategyAttemptDiagnostic]
    ) -> String? {
        let rangeResult = AXHelpers.readRawValue(element, attribute: kAXSelectedTextRangeAttribute as String)
        guard let rangeValue = rangeResult.value else {
            attempts.append(
                StrategyAttemptDiagnostic(
                    strategy: .selectedRangeValue,
                    role: role,
                    attribute: kAXSelectedTextRangeAttribute as String,
                    outcome: outcome(for: rangeResult.error)
                )
            )
            return nil
        }

        guard let range = cfRange(from: rangeValue) else {
            attempts.append(
                StrategyAttemptDiagnostic(
                    strategy: .selectedRangeValue,
                    role: role,
                    attribute: kAXSelectedTextRangeAttribute as String,
                    outcome: .conversionFailed
                )
            )
            return nil
        }

        guard range.length > 0 else {
            attempts.append(
                StrategyAttemptDiagnostic(
                    strategy: .selectedRangeValue,
                    role: role,
                    attribute: kAXSelectedTextRangeAttribute as String,
                    outcome: .empty
                )
            )
            return nil
        }

        let valueResult: AXReadResult<String> = AXHelpers.readValue(element, attribute: kAXValueAttribute as String)
        guard let value = valueResult.value else {
            attempts.append(
                StrategyAttemptDiagnostic(
                    strategy: .selectedRangeValue,
                    role: role,
                    attribute: kAXValueAttribute as String,
                    outcome: outcome(for: valueResult.error)
                )
            )
            return nil
        }

        guard let substring = AXHelpers.substring(value, cfRange: range) else {
            attempts.append(
                StrategyAttemptDiagnostic(
                    strategy: .selectedRangeValue,
                    role: role,
                    attribute: kAXValueAttribute as String,
                    outcome: .conversionFailed
                )
            )
            return nil
        }

        let text = Self.normalizedSelection(substring)
        attempts.append(
            StrategyAttemptDiagnostic(
                strategy: .selectedRangeValue,
                role: role,
                attribute: kAXValueAttribute as String,
                outcome: text == nil ? .empty : .success
            )
        )
        return text
    }

    private func selectedTextMarkerRange(
        from element: AXUIElement,
        role: String?,
        attempts: inout [StrategyAttemptDiagnostic]
    ) -> String? {
        let markerRange = AXHelpers.readRawValue(element, attribute: AXTextMarkerAttributes.selectedTextMarkerRange)
        guard let parameter = markerRange.value else {
            attempts.append(
                StrategyAttemptDiagnostic(
                    strategy: .selectedTextMarkerRange,
                    role: role,
                    attribute: AXTextMarkerAttributes.selectedTextMarkerRange,
                    outcome: outcome(for: markerRange.error)
                )
            )
            return nil
        }
        let result = AXHelpers.readParameterizedString(
            element,
            attribute: AXTextMarkerAttributes.stringForTextMarkerRange,
            parameter: parameter
        )
        let text = Self.normalizedSelection(result.value)
        attempts.append(
            StrategyAttemptDiagnostic(
                strategy: .selectedTextMarkerRange,
                role: role,
                attribute: AXTextMarkerAttributes.stringForTextMarkerRange,
                outcome: text == nil ? outcome(for: result.error) : .success
            )
        )
        return text
    }

    private func outcome(for error: AXError) -> StrategyAttemptOutcome {
        switch error {
        case .success:
            return .empty
        case .attributeUnsupported, .parameterizedAttributeUnsupported:
            return .unsupported
        default:
            return .axError
        }
    }

    private func cfRange(from value: CFTypeRef) -> CFRange? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }

        var range = CFRange(location: 0, length: 0)
        guard AXValueGetValue(value as! AXValue, .cfRange, &range) else { return nil }
        return range
    }
}
