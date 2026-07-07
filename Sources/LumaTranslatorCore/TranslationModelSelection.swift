import Foundation

public protocol TranslationModelMenuStateProviding: AnyObject {
    func modelMenuState() -> TranslationModelMenuState
}

public protocol TranslationModelSelectionProviding: TranslationModelMenuStateProviding {
    func selectModel(named modelName: String) throws -> Bool
}

public struct TranslationModelMenuState: Equatable, Sendable {
    public let currentModelName: String
    public let candidateModelNames: [String]

    public init(
        currentModelName: String,
        candidateModelNames: [String],
        fallbackModelName: String = SettingsStore.Defaults.modelName
    ) {
        let normalizedFallback = Self.normalized(fallbackModelName) ?? SettingsStore.Defaults.modelName
        let normalizedCurrent = Self.normalized(currentModelName) ?? normalizedFallback
        self.currentModelName = normalizedCurrent
        self.candidateModelNames = Self.uniqueModelNames(
            currentModelName: normalizedCurrent,
            candidateModelNames: candidateModelNames
        )
    }

    private static func uniqueModelNames(
        currentModelName: String,
        candidateModelNames: [String]
    ) -> [String] {
        var seen = Set<String>()
        var result: [String] = []

        for modelName in [currentModelName] + candidateModelNames {
            guard let normalized = normalized(modelName), !seen.contains(normalized) else {
                continue
            }
            seen.insert(normalized)
            result.append(normalized)
        }

        return result
    }

    private static func normalized(_ modelName: String) -> String? {
        let trimmed = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
