<p align="center">
  <img src="Packaging/Resources/AppIcon.svg" width="144" alt="Luma Translator Logo">
</p>

<h1 align="center">Luma Translator</h1>

<p align="center">
  一款由 AI 驱动的原生 macOS 菜单栏翻译工具。
</p>

<p align="center">
  <a href="README.md">English</a> | 简体中文
</p>

Luma Translator 可在不同应用中捕获选中的文本，并在指针附近的浮动面板中流式显示译文。

## 功能

- 通过 macOS 辅助功能 API 捕获系统范围内选中的文本
- 从可配置的模型端点流式获取译文
- 支持 OpenAI 兼容、Anthropic 和 Google Gemini 提供商协议
- 内置 OpenAI、Anthropic、OpenRouter、DeepSeek、Google Gemini、Ollama
  以及自定义 OpenAI 兼容服务的端点模板
- 可配置翻译、隐藏面板和重新翻译快捷键
- 自动检测或手动选择源语言，并可设置主要和次要目标语言
- 可选择启用增强捕获：如果用户触发翻译时通过常规辅助功能无法捕获文本，
  **启用并重试** 会开启剪贴板回退并重试
- 使用钥匙串存储 API 密钥，并提供忽略应用、外观设置、可选的自动复制和登录时启动功能
- 在配置正确的打包发行版中提供 Sparkle 更新

## 系统要求

- macOS 15.0 或更高版本
- 从源码构建需要 Swift 6.0 或更高版本
- 文本捕获和全局快捷键需要辅助功能权限
- 已配置的模型端点；远程服务通常需要您自己的 API 密钥，而 Ollama
  等端点可能允许密钥留空

## 安装发行版

从 [GitHub Releases](https://github.com/DongqiShen/Luma-Translator/releases)
下载最新的 DMG。目前的发布包未经签名和公证。将其中的 **Luma Translator**
拖入 `/Applications`，推出已挂载的磁盘映像，然后按住 Control 键点按已安装的应用并
选择 **打开**。如果 macOS 仍然阻止打开，请前往
**系统设置 → 隐私与安全性** 中允许打开。

有关首次启动和 Gatekeeper 故障排除的完整指南，请参阅
[安装说明](docs/INSTALLATION.md)。

## 首次使用设置

1. 打开 Luma Translator 并完成新手引导。
2. 出现提示时授予辅助功能权限。
3. 打开 **设置 → 模型**，选择或添加端点，选择模型，并在需要时保存其 API 密钥。
4. 检查语言和快捷键设置。默认设置为：源语言自动检测，主要目标语言为中文，
   次要目标语言为英文，使用 OpenAI 和 `gpt-4.1`，按 `⌥ Space` 翻译，
   按 `⌥ T` 隐藏面板，按 `⌥ R` 重新翻译。

增强文本捕获、自动复制和翻译历史默认关闭。

## 隐私

- 选中的文本只会发送到您配置的模型端点。远程提供商会根据其自身的隐私条款接收该文本。
- API 密钥存储在 macOS 钥匙串中。
- 翻译历史仅存储在本地，并且默认关闭。
- 常规选中文本捕获需要辅助功能权限。浏览器捕获还可能请求 macOS 自动化权限。
- 增强文本捕获是可选功能，并且默认关闭。当常规辅助功能捕获失败时，它可能会临时使用剪贴板。

## 使用方法

在受支持且未被忽略的应用中选中文本，然后按 `⌥ Space`。译文会流式显示在浮动面板中。
按 `⌥ R` 再次翻译，按 `⌥ T` 隐藏面板。所有快捷键均可在设置中配置。

## 构建并运行

```bash
git clone https://github.com/DongqiShen/Luma-Translator.git
cd Luma-Translator
swift run LumaTranslator
```

您也可以在 Xcode 中打开 `Package.swift`，然后运行 `LumaTranslator` scheme。

## 架构

SwiftPM 定义了七个库目标和三个可执行目标（target）：

```text
Sources/
├── LumaTranslatorCore/          # 库目标：共享模型、协议和设置键
├── LumaSelectionProbeCore/      # 库目标：辅助功能树扫描与提取
├── LumaTranslatorPanel/         # 库目标：浮动翻译面板
├── LumaTranslatorOnboarding/    # 库目标：首次启动新手引导
├── LumaTranslatorServices/      # 库目标：提供商、钥匙串、快捷键和更新
├── LumaTranslatorSettings/      # 库目标：设置界面
└── LumaTranslator/              # LumaTranslatorAppCore 库目标 + 主可执行目标

Demo/
├── LumaSelectionProbeDemo/      # 可执行目标：选区捕获演示
└── LumaPanelDemo/               # 可执行目标：面板 UI 演示
```

`LumaTranslatorAppCore` 由 `Sources/LumaTranslator` 中选定的源文件组成，负责应用工作流
与协调逻辑；`LumaTranslator` 主可执行目标负责组装 macOS 应用并提供 UI 外壳。

## 开发演示

```bash
swift run LumaSelectionProbeDemo
swift run LumaPanelDemo
```

## 测试、Lint 和 CI

使用以下命令运行完整的本地 CI 套件：

```bash
Scripts/ci.sh
```

`Scripts/ci.sh` 会构建项目、执行 Swift 测试套件以及 `Scripts/Tests/`
下的所有 shell 测试。GitHub Actions CI 工作流会执行仓库的 pre-commit
检查和此 CI 脚本。开发期间可使用以下针对性检查：

```bash
swift test
Scripts/lint.sh
Scripts/Tests/check-architecture-boundaries-test.sh
Scripts/Tests/check-architecture-boundaries.sh
```

## 打包与发布

使用以下命令创建未签名的本地测试包：

```bash
Scripts/package-macos.sh
```

此命令会生成 `dist/Luma Translator.app` 和
`dist/Luma-Translator-<version>.dmg`。仅当打包发行版同时提供有效的 HTTPS
`SUFeedURL` 和非空的 `SUPublicEDKey` 时，Sparkle 更新才可用。发布工作流通过
`REQUIRE_UPDATE_CONFIG=1` 强制执行此配置。

有关安装详情，请参阅[安装说明](docs/INSTALLATION.md)；有关签名、公证、Sparkle
和发布流程，请参阅[发布说明](docs/RELEASING.md)。

## 项目政策

- [贡献指南](CONTRIBUTING.md)
- [安全政策](SECURITY.md)
- [许可证](LICENSE)
