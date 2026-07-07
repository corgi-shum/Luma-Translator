import Foundation
import NaturalLanguage
import LumaTranslatorCore

/// Detects the dominant language of text using Apple's NLLanguageRecognizer.
public final class LanguageDetector: LanguageDetecting, Sendable {
    public init() {}

    /// Detects the dominant language of the given text.
    /// Returns nil if detection confidence is too low or the language is unrecognized.
    public func detectLanguage(for text: String) -> TranslationLanguage? {
        guard !text.isEmpty else { return nil }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)

        guard let dominantLanguage = recognizer.dominantLanguage else { return nil }

        let hypotheses = recognizer.languageHypotheses(withMaximum: 1)
        guard let confidence = hypotheses[dominantLanguage], confidence > 0.5 else {
            return nil
        }

        return TranslationLanguage.from(languageCode: dominantLanguage.rawValue)
    }
}
