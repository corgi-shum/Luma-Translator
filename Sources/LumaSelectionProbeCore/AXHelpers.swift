import Cocoa

struct CFHashableAXUIElement: Hashable {
    let element: AXUIElement

    init(_ element: AXUIElement) {
        self.element = element
    }

    static func == (lhs: CFHashableAXUIElement, rhs: CFHashableAXUIElement) -> Bool {
        CFEqual(lhs.element, rhs.element)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(CFHash(element))
    }
}

public struct AXReadResult<Value> {
    public let value: Value?
    public let error: AXError

    public init(value: Value?, error: AXError) {
        self.value = value
        self.error = error
    }

    public var isSuccess: Bool {
        error == .success && value != nil
    }
}

public struct AXParameterizedReadResult<Value> {
    public let value: Value?
    public let error: AXError

    public init(value: Value?, error: AXError) {
        self.value = value
        self.error = error
    }

    public var isSuccess: Bool {
        error == .success && value != nil
    }
}

public enum AXTextMarkerAttributes {
    public static let selectedTextMarkerRange = "AXSelectedTextMarkerRange"
    public static let stringForTextMarkerRange = "AXStringForTextMarkerRange"
}

public final class AXHelpers {

    // MARK: - Generic value copy

    static func copyValue<T>(_ element: AXUIElement, attribute: String) -> T? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard error == .success, let value else { return nil }
        return value as? T
    }

    public static func readValue<T>(_ element: AXUIElement, attribute: String) -> AXReadResult<T> {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return AXReadResult(value: value as? T, error: error)
    }

    public static func readRawValue(_ element: AXUIElement, attribute: String) -> AXReadResult<CFTypeRef> {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return AXReadResult(value: value, error: error)
    }

    // MARK: - Element

    static func copyElement(_ element: AXUIElement, attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard error == .success, let value else { return nil }
        guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    // MARK: - CFRange (for AXSelectedTextRange)

    static func copyCFRange(_ element: AXUIElement, attribute: String) -> CFRange? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard error == .success, let value else { return nil }
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }

        var range = CFRange(location: 0, length: 0)
        guard AXValueGetValue(value as! AXValue, .cfRange, &range) else { return nil }
        return range
    }

    // MARK: - Attribute names

    static func copyAttributeNames(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        let error = AXUIElementCopyAttributeNames(element, &names)
        guard error == .success, let names else { return [] }
        return names as [AnyObject] as? [String] ?? []
    }

    // MARK: - Parameterized attributes

    static func copyParameterizedAttributeNames(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        let error = AXUIElementCopyParameterizedAttributeNames(element, &names)
        guard error == .success, let names else { return [] }
        return names as [AnyObject] as? [String] ?? []
    }

    static func supportsParameterizedAttribute(_ element: AXUIElement, _ attribute: String) -> Bool {
        copyParameterizedAttributeNames(element).contains(attribute)
    }

    // MARK: - Raw value (for passing to parameterized calls)

    static func copyRawValue(_ element: AXUIElement, attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard error == .success else { return nil }
        return value
    }

    public static func readParameterizedString(
        _ element: AXUIElement,
        attribute: String,
        parameter: CFTypeRef
    ) -> AXParameterizedReadResult<String> {
        var result: CFTypeRef?
        let error = AXUIElementCopyParameterizedAttributeValue(
            element,
            attribute as CFString,
            parameter,
            &result
        )
        return AXParameterizedReadResult(value: result as? String, error: error)
    }

    // MARK: - Children

    static func copyChildren(_ element: AXUIElement) -> [AXUIElement] {
        copyValue(element, attribute: kAXChildrenAttribute as String) ?? []
    }

    public static func copyWindows(_ appElement: AXUIElement) -> [AXUIElement] {
        copyValue(appElement, attribute: kAXWindowsAttribute as String) ?? []
    }

    public static func isVisible(_ element: AXUIElement) -> Bool {
        copyValue(element, attribute: "AXVisible") ?? true
    }

    public static func isEnabled(_ element: AXUIElement) -> Bool {
        copyValue(element, attribute: kAXEnabledAttribute as String) ?? true
    }

    // MARK: - Role / Subrole

    static func role(_ element: AXUIElement) -> String? {
        copyValue(element, attribute: kAXRoleAttribute as String)
    }

    static func subrole(_ element: AXUIElement) -> String? {
        copyValue(element, attribute: kAXSubroleAttribute as String)
    }

    // MARK: - String substring using UTF-16 offsets

    static func substring(_ string: String, cfRange: CFRange) -> String? {
        let ns = string as NSString
        guard cfRange.location >= 0,
            cfRange.length > 0,
            cfRange.location + cfRange.length <= ns.length
        else {
            return nil
        }
        return ns.substring(
            with: NSRange(location: cfRange.location, length: cfRange.length)
        )
    }
}
