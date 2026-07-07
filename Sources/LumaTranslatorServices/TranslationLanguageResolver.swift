import Foundation
import LumaTranslatorCore

public protocol LanguageDetecting: Sendable {
    func detectLanguage(for text: String) -> TranslationLanguage?
}

public struct ResolvedTranslationLanguages: Equatable, Sendable {
    public let sourceLanguage: String
    public let targetLanguage: String
    public let detectedLanguage: TranslationLanguage?
    public let isSourceUnresolved: Bool
}

public struct TranslationLanguageResolver: Sendable {
    private let detector: any LanguageDetecting

    public init(detector: any LanguageDetecting = LanguageDetector()) {
        self.detector = detector
    }

    public func resolve(
        text: String,
        requestedSourceLanguage: String,
        primaryTargetLanguage: String,
        secondaryTargetLanguage: String
    ) -> ResolvedTranslationLanguages {
        if requestedSourceLanguage == TranslationLanguage.auto.rawValue {
            guard let detectedLanguage = detector.detectLanguage(for: text) else {
                return ResolvedTranslationLanguages(
                    sourceLanguage: TranslationLanguage.auto.rawValue,
                    targetLanguage: primaryTargetLanguage,
                    detectedLanguage: nil,
                    isSourceUnresolved: true
                )
            }

            let sourceLanguage = detectedLanguage.rawValue
            return ResolvedTranslationLanguages(
                sourceLanguage: sourceLanguage,
                targetLanguage: targetLanguage(
                    forSourceLanguage: sourceLanguage,
                    primaryTargetLanguage: primaryTargetLanguage,
                    secondaryTargetLanguage: secondaryTargetLanguage
                ),
                detectedLanguage: detectedLanguage,
                isSourceUnresolved: false
            )
        }

        return ResolvedTranslationLanguages(
            sourceLanguage: requestedSourceLanguage,
            targetLanguage: targetLanguage(
                forSourceLanguage: requestedSourceLanguage,
                primaryTargetLanguage: primaryTargetLanguage,
                secondaryTargetLanguage: secondaryTargetLanguage
            ),
            detectedLanguage: nil,
            isSourceUnresolved: false
        )
    }

    private func targetLanguage(
        forSourceLanguage sourceLanguage: String,
        primaryTargetLanguage: String,
        secondaryTargetLanguage: String
    ) -> String {
        sourceLanguage == primaryTargetLanguage ? secondaryTargetLanguage : primaryTargetLanguage
    }
}
