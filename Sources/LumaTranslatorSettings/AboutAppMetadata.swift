import Foundation

struct AboutAppMetadata {
    let displayName: String
    let version: String
    let build: String

    init(infoDictionary: [String: Any] = Bundle.main.infoDictionary ?? [:]) {
        displayName =
            Self.nonBlankString(
                infoDictionary["CFBundleDisplayName"]
            ) ?? Self.nonBlankString(
                infoDictionary["CFBundleName"]
            ) ?? "Luma Translator"
        version =
            Self.nonBlankString(
                infoDictionary["CFBundleShortVersionString"]
            ) ?? "—"
        build =
            Self.nonBlankString(
                infoDictionary["CFBundleVersion"]
            ) ?? "—"
    }

    private static func nonBlankString(_ value: Any?) -> String? {
        guard let value = value as? String,
            !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return nil
        }
        return value
    }
}
