import Foundation
import LumaTranslatorCore

public enum SettingsCategory: String, CaseIterable, Identifiable {
    case general
    case appearance
    case translation
    case languages
    case models
    case privacy
    case shortcuts
    case about

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .general: AppLocalization.string("category.general")
        case .appearance: AppLocalization.string("category.appearance")
        case .translation: AppLocalization.string("category.translation")
        case .languages: AppLocalization.string("category.languages")
        case .models: AppLocalization.string("category.models")
        case .privacy: AppLocalization.string("category.privacy")
        case .shortcuts: AppLocalization.string("category.shortcuts")
        case .about: AppLocalization.string("category.about")
        }
    }

    public var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintbrush"
        case .translation: "text.bubble"
        case .languages: "globe"
        case .models: "cpu"
        case .privacy: "hand.raised"
        case .shortcuts: "keyboard"
        case .about: "info.circle"
        }
    }
}

extension SettingsCategory {
    var searchableItems: [SearchableSetting] {
        switch self {
        case .general:
            return [
                SearchableSetting(
                    id: "general.appLanguage", title: AppLocalization.string("settings.general.appLanguage"),
                    description: AppLocalization.string("settings.general.appLanguage.followSystem"),
                    category: .general, keywords: ["language", "locale", "localization"],
                    localizedKeywords: ["语言", "界面语言", "本地化"]),
                SearchableSetting(
                    id: "general.launchAtLogin", title: AppLocalization.string("search.general.launchAtLogin"),
                    description: AppLocalization.string("search.general.launchAtLogin.description"), category: .general,
                    keywords: ["startup", "auto start"], localizedKeywords: ["启动", "登录", "自动启动", "开机"]),
                SearchableSetting(
                    id: "general.afterTranslation", title: AppLocalization.string("search.general.afterTranslation"),
                    description: AppLocalization.string("search.general.afterTranslation.description"),
                    category: .general, keywords: ["behavior", "copy", "hide"], localizedKeywords: ["翻译后", "复制", "隐藏"]),
                SearchableSetting(
                    id: "general.ignoredApps", title: AppLocalization.string("settings.general.ignoredApps"),
                    description: AppLocalization.string("settings.general.ignoreList.empty"), category: .general,
                    keywords: ["ignore", "excluded", "apps"], localizedKeywords: ["忽略", "排除", "应用"]),
            ]
        case .appearance:
            return [
                SearchableSetting(
                    id: "appearance.theme", title: AppLocalization.string("search.appearance.theme"),
                    description: AppLocalization.string("search.appearance.theme.description"), category: .appearance,
                    keywords: ["theme", "dark", "light", "appearance"], localizedKeywords: ["主题", "深色", "浅色", "外观"]),
                SearchableSetting(
                    id: "appearance.font", title: AppLocalization.string("search.appearance.font"),
                    description: AppLocalization.string("search.appearance.font.description"), category: .appearance,
                    keywords: ["font", "size", "line spacing"], localizedKeywords: ["字体", "大小", "行距"]),
                SearchableSetting(
                    id: "appearance.glassEffect", title: AppLocalization.string("search.appearance.glassEffect"),
                    description: AppLocalization.string("search.appearance.glassEffect.description"),
                    category: .appearance, keywords: ["glass", "blur", "material", "transparency"],
                    localizedKeywords: ["玻璃", "模糊", "材质", "透明度"]),
                SearchableSetting(
                    id: "appearance.panel", title: AppLocalization.string("search.appearance.panel"),
                    description: AppLocalization.string("search.appearance.panel.description"), category: .appearance,
                    keywords: ["panel", "width", "corner", "shadow"], localizedKeywords: ["面板", "宽度", "圆角", "阴影"]),
            ]
        case .translation:
            return [
                SearchableSetting(
                    id: "translation.displayPosition",
                    title: AppLocalization.string("search.translation.displayPosition"), description: nil,
                    category: .translation, keywords: ["position", "cursor"], localizedKeywords: ["显示位置", "光标"]),
                SearchableSetting(
                    id: "translation.showOriginal", title: AppLocalization.string("search.translation.showOriginal"),
                    description: nil, category: .translation, keywords: ["original", "source"],
                    localizedKeywords: ["原文", "显示原文"]),
                SearchableSetting(
                    id: "translation.autoCopy", title: AppLocalization.string("search.translation.autoCopy"),
                    description: nil, category: .translation, keywords: ["auto copy"], localizedKeywords: ["自动复制"]),
                SearchableSetting(
                    id: "translation.systemPrompt",
                    title: AppLocalization.string("search.translation.systemPrompt"),
                    description: AppLocalization.string("settings.translation.systemPrompt.description"),
                    category: .translation,
                    keywords: ["system prompt", "prompt", "translation instruction"],
                    localizedKeywords: ["系统提示词", "提示词", "翻译指令"]
                ),
            ]
        case .languages:
            return [
                SearchableSetting(
                    id: "languages.sourceLanguage", title: AppLocalization.string("search.languages.sourceLanguage"),
                    description: nil, category: .languages, keywords: ["auto detect", "source"],
                    localizedKeywords: ["源语言", "自动检测"]),
                SearchableSetting(
                    id: "languages.primaryTarget", title: AppLocalization.string("search.languages.primaryTarget"),
                    description: nil, category: .languages, keywords: ["target", "primary"],
                    localizedKeywords: ["主要目标语言"]),
                SearchableSetting(
                    id: "languages.secondaryTarget", title: AppLocalization.string("search.languages.secondaryTarget"),
                    description: nil, category: .languages, keywords: ["secondary", "fallback"],
                    localizedKeywords: ["次要目标语言"]),
                SearchableSetting(
                    id: "languages.preserveTerms", title: AppLocalization.string("search.languages.preserveTerms"),
                    description: nil, category: .languages, keywords: ["preserve", "proper nouns"],
                    localizedKeywords: ["保留术语", "专有名词"]),
            ]
        case .models:
            return [
                SearchableSetting(
                    id: "models.provider", title: AppLocalization.string("search.models.provider"), description: nil,
                    category: .models, keywords: ["openai", "api"], localizedKeywords: ["提供商", "服务商"]),
                SearchableSetting(
                    id: "models.modelName", title: AppLocalization.string("search.models.modelName"), description: nil,
                    category: .models, keywords: ["gpt", "model"], localizedKeywords: ["模型", "模型名称"]),
                SearchableSetting(
                    id: "models.apiKey", title: AppLocalization.string("search.models.apiKey"), description: nil,
                    category: .models, keywords: ["key", "auth"], localizedKeywords: ["密钥", "API 密钥"]),
            ]
        case .privacy:
            return [
                SearchableSetting(
                    id: "privacy.saveHistory", title: AppLocalization.string("search.privacy.saveHistory"),
                    description: nil, category: .privacy, keywords: ["history", "log"],
                    localizedKeywords: ["保存历史", "历史记录"]),
                SearchableSetting(
                    id: "privacy.enhancedTextCapture",
                    title: AppLocalization.string("settings.privacy.enhancedTextCapture"),
                    description: AppLocalization.string("settings.privacy.enhancedTextCapture.description"),
                    category: .privacy,
                    keywords: ["enhanced text capture", "clipboard", "selection", "copy fallback"],
                    localizedKeywords: ["增强文本捕获", "剪贴板", "划词", "复制"]
                ),
            ]
        case .shortcuts:
            return [
                SearchableSetting(
                    id: "shortcuts.globalTranslate", title: AppLocalization.string("search.shortcuts.globalTranslate"),
                    description: nil, category: .shortcuts, keywords: ["shortcut", "hotkey"],
                    localizedKeywords: ["快捷键", "全局翻译"]),
                SearchableSetting(
                    id: "shortcuts.showHide", title: AppLocalization.string("search.shortcuts.showHide"),
                    description: nil, category: .shortcuts, keywords: ["toggle"], localizedKeywords: ["显示隐藏", "切换"]),
                SearchableSetting(
                    id: "shortcuts.retranslate", title: AppLocalization.string("search.shortcuts.retranslate"),
                    description: nil, category: .shortcuts, keywords: ["retranslate"], localizedKeywords: ["重新翻译"]),
            ]
        case .about:
            return [
                SearchableSetting(
                    id: "about.version", title: AppLocalization.string("search.about.version"),
                    description: AppLocalization.string("search.about.version.description"), category: .about,
                    keywords: ["version", "build"], localizedKeywords: ["版本"]),
                SearchableSetting(
                    id: "about.checkUpdates", title: AppLocalization.string("search.about.checkUpdates"),
                    description: AppLocalization.string("search.about.checkUpdates.description"), category: .about,
                    keywords: ["update", "upgrade"], localizedKeywords: ["更新", "检查更新"]),
                SearchableSetting(
                    id: "about.help", title: AppLocalization.string("search.about.help"),
                    description: AppLocalization.string("search.about.help.description"), category: .about,
                    keywords: ["help", "support"], localizedKeywords: ["帮助", "支持"]),
                SearchableSetting(
                    id: "about.feedback", title: AppLocalization.string("search.about.feedback"),
                    description: AppLocalization.string("search.about.feedback.description"), category: .about,
                    keywords: ["feedback", "report"], localizedKeywords: ["反馈", "报告"]),
            ]
        }
    }
}
