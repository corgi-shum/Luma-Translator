import Foundation
import LumaTranslatorCore

struct TranslationPromptBuilder {
    let defaultBasePrompt: String

    init(defaultBasePrompt: String = SettingsStore.Defaults.translationSystemPrompt) {
        self.defaultBasePrompt = defaultBasePrompt
    }

    func build(
        basePrompt: String?,
        preserveTerms: Bool,
        detectedLanguage: TranslationLanguage? = nil
    ) -> String {
        var prompt = resolvedBasePrompt(from: basePrompt)

        if let detectedLanguage {
            prompt += " The source language has been detected as \(detectedLanguage.rawValue)."
        }

        if preserveTerms {
            prompt += " Preserve product names, proper nouns, and technical terms in their original form."
        }

        return prompt
    }

    private func resolvedBasePrompt(from basePrompt: String?) -> String {
        guard let basePrompt else { return defaultBasePrompt }
        let trimmed = basePrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultBasePrompt : basePrompt
    }
}
