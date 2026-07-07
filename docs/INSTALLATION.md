# Luma Translator 安装与发布指南

本文说明如何从源码生成 macOS DMG、安装 Luma Translator、完成首次启动设置，以及如何制作可分发给其他用户的签名公证版本。

## 1. 两种安装方式

### 仅在自己的 Mac 上使用

生成无签名 DMG 即可。此方式不需要 Apple Developer 账号，但首次打开时 macOS 可能显示开发者验证提示。

### 分发给其他用户

应使用 Developer ID 签名并提交 Apple 公证。否则其他用户通常会遇到 Gatekeeper 拦截，不适合作为正式发布包。

## 2. 环境要求

- macOS 15 或更高版本
- Xcode Command Line Tools
- Swift 6 工具链
- Git

检查环境：

```bash
xcode-select -p
swift --version
git --version
```

如果尚未安装 Xcode Command Line Tools：

```bash
xcode-select --install
```

进入项目根目录：

```bash
cd /Users/dongqishen/Workspace/Luma-Translator
```

建议先确认项目可以构建：

```bash
swift build --product LumaTranslator
```

### 开发首次启动向导

开发构建使用 `com.luma-translator.app.debug` 偏好设置域。需要重新测试首次启动向导时，在项目根目录运行：

```bash
./script/build_and_run.sh --onboarding
```

该命令会重置开发域的完成标记、构建 `Luma Translator Dev.app` 并启动向导。它不会修改正式安装版本的偏好设置，也不会停止正式 `LumaTranslator` 进程。

只重置开发标记而不启动应用时使用：

```bash
Scripts/reset-onboarding.sh
```

## 3. 生成本地 DMG

项目已经提供独立打包脚本：

```bash
Scripts/package-macos.sh
```

默认配置为：

- Release 构建
- Bundle ID：`com.luma-translator.app`
- 版本：`0.1.0`
- Build Number：`1`
- 不签名
- 不公证

指定版本：

```bash
VERSION="0.2.0" \
BUILD_NUMBER="2" \
Scripts/package-macos.sh
```

脚本完成后会生成：

```text
"dist/Luma Translator.app"
dist/Luma-Translator-0.2.0.dmg
```

打包过程会：

1. 使用 SwiftPM 构建 Release 版本。
2. 创建标准的 `Luma Translator.app`。
3. 复制 SwiftPM 资源包和 Sparkle Framework。
4. 生成应用图标。
5. 创建带有 Applications 快捷方式的 DMG。
6. 验证生成的 DMG。

## 4. 从 DMG 安装

从旧版 Translator 升级时，Luma Translator 会迁移可识别的偏好设置和
Keychain 凭据。由于 Bundle ID 已改变，macOS 会把它视为新的应用身份，
因此必须重新授予辅助功能权限。

1. 双击 `dist/Luma-Translator-<version>.dmg`。
2. 将 `Luma Translator.app` 拖到窗口中的 `Applications`。
3. 等待复制完成。
4. 弹出 Luma Translator 安装磁盘。
5. 在 Finder 的“应用程序”目录中打开 Luma Translator。

不要直接长期运行 DMG 内的应用。辅助功能权限与应用路径、签名身份有关，应先复制到 `/Applications` 再授权。

## 5. 打开无签名本地版本

自己生成的无签名应用可能被 Gatekeeper 阻止。

优先使用以下方式打开：

1. 在 Finder 中打开“应用程序”。
2. 按住 Control 点击 `Luma Translator.app`。
3. 选择“打开”。
4. 在确认窗口中再次选择“打开”。

也可以进入：

```text
系统设置 > 隐私与安全性
```

在安全提示区域选择“仍要打开”。

仅当确认 DMG 是自己从当前源码构建时，才使用下面的本地排查命令：

```bash
xattr -dr com.apple.quarantine "/Applications/Luma Translator.app"
open "/Applications/Luma Translator.app"
```

正式分发版本不应要求用户执行 `xattr`。

## 6. 首次启动设置

Luma Translator 首次启动时会显示四步设置向导：

1. **欢迎**：介绍菜单栏应用和基本操作。
2. **辅助功能**：引导授予必要权限。
3. **使用方式**：介绍选中文本和快捷键。
4. **完成**：开始使用，或继续配置翻译模型。

### 授予辅助功能权限

在设置向导中点击“打开系统设置”，然后进入：

```text
系统设置 > 隐私与安全性 > 辅助功能
```

打开 Luma Translator 对应的开关，然后返回 Luma Translator。向导会自动重新检查权限。

如果列表中存在旧版本 Luma Translator：

1. 删除旧条目。
2. 确认当前应用位于 `/Applications/Luma Translator.app`。
3. 重新打开 Luma Translator。
4. 再次添加或启用 Luma Translator。

### 浏览器自动化权限

从浏览器捕获选中文本时，Luma Translator 可能会请求自动化权限。您可以在以下位置
查看或更改授权：

```text
系统设置 > 隐私与安全性 > 自动化
```

拒绝自动化权限只会使相应的浏览器捕获不可用；常规的辅助功能捕获仍然可用。

### 默认快捷键

- `⌥ Space`：翻译选中的文本
- `⌥ T`：显示或隐藏翻译窗口
- `⌥ R`：重新翻译

快捷键可以在 Luma Translator 设置中修改。

### 配置翻译模型

如果当前模型需要 API Key，在向导最后选择“配置翻译模型”，或从菜单栏打开：

```text
设置 > 模型
```

本地部署且允许空 API Key 的模型端点不需要填写凭据。

## 7. 验证安装结果

确认应用存在：

```bash
test -d "/Applications/Luma Translator.app"
```

查看应用元数据：

```bash
plutil -p "/Applications/Luma Translator.app"/Contents/Info.plist
```

确认 Bundle ID：

```bash
defaults read "/Applications/Luma Translator.app"/Contents/Info CFBundleIdentifier
```

预期输出：

```text
com.luma-translator.app
```

运行应用：

```bash
open "/Applications/Luma Translator.app"
```

Luma Translator 是菜单栏应用。完成首次设置后，没有普通主窗口是正常行为。

## 8. 创建签名版本

正式分发需要 Apple Developer Program 中的 `Developer ID Application` 证书。

查看可用签名身份：

```bash
security find-identity -v -p codesigning
```

使用签名身份打包：

```bash
VERSION="0.2.0" \
BUILD_NUMBER="2" \
DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)" \
Scripts/package-macos.sh
```

验证应用签名：

```bash
codesign --verify --deep --strict --verbose=2 "dist/Luma Translator.app"
codesign -dv --verbose=4 "dist/Luma Translator.app"
```

未经过公证时，签名版本仍可能被其他用户的 Gatekeeper 拦截。

## 9. 创建公证版本

先将 App Store Connect 凭据保存到钥匙串。密码应使用 Apple ID 的 App 专用密码：

```bash
xcrun notarytool store-credentials luma-translator-notary-profile \
  --apple-id "developer@example.com" \
  --team-id "TEAMID" \
  --password "app-specific-password"
```

然后执行签名、公证和 staple：

```bash
VERSION="0.2.0" \
BUILD_NUMBER="2" \
DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)" \
NOTARIZE=1 \
NOTARYTOOL_PROFILE="luma-translator-notary-profile" \
Scripts/package-macos.sh
```

脚本会依次：

1. 签名嵌套资源、Sparkle Framework 和应用。
2. 创建 DMG。
3. 将 DMG 提交给 `notarytool`。
4. 等待 Apple 返回结果。
5. 将公证票据 staple 到 DMG。
6. 验证 staple。

最终验证：

```bash
hdiutil verify dist/Luma-Translator-0.2.0.dmg
xcrun stapler validate dist/Luma-Translator-0.2.0.dmg
spctl --assess --type open --context context:primary-signature -v dist/Luma-Translator-0.2.0.dmg
```

## 10. 更新应用

手动更新流程：

1. 退出正在运行的 Luma Translator。
2. 打开新版本 DMG。
3. 将新的 `Luma Translator.app` 拖入 Applications。
4. 确认替换旧版本。
5. 重新打开 Luma Translator。

使用相同 Bundle ID 和稳定签名身份时，设置通常会保留。无签名版本、签名身份变化或应用路径变化可能导致 macOS 要求重新授予辅助功能权限。

## 11. 卸载

退出应用：

```bash
pkill -x LumaTranslator
```

删除应用：

```bash
rm -rf "/Applications/Luma Translator.app"
```

若要同时删除偏好设置：

```bash
defaults delete com.luma-translator.app
```

辅助功能授权建议在下面的位置手动删除：

```text
系统设置 > 隐私与安全性 > 辅助功能
```

只重置 Luma Translator 的辅助功能授权：

```bash
tccutil reset Accessibility com.luma-translator.app
```

这些操作不会自动删除钥匙串中的模型 API Key。如需彻底清理，请在“钥匙串访问”中确认条目名称和内容后再手动删除。

## 12. 重置首次启动向导

默认命令只重置开发构建（`com.luma-translator.app.debug`）：

```bash
Scripts/reset-onboarding.sh
```

如需重新查看安装在 `/Applications` 中的正式版本向导，必须显式选择 release 域：

```bash
pkill -x LumaTranslator || true
Scripts/reset-onboarding.sh --release
open "/Applications/Luma Translator.app"
```

先退出 Luma Translator，确保下次启动时重新检查向导完成状态。脚本会打印受影响的偏好设置域和键，并且只删除 `onboarding.completedVersion`。它不会清除模型、快捷键、语言或其他默认设置，也不会重置辅助功能授权。

## 13. 常见问题

### DMG 打包失败

确认这些工具存在：

```bash
command -v swift
command -v hdiutil
command -v osascript
command -v qlmanage
command -v sips
command -v iconutil
command -v plutil
```

清理生成目录后重试：

```bash
rm -rf dist .packaging-build
Scripts/package-macos.sh
```

### 应用打开后看不到窗口

完成首次设置后，Luma Translator 只显示在菜单栏，这是正常行为。点击菜单栏图标可以打开设置或退出应用。

### 快捷键没有反应

检查：

1. Luma Translator 是否正在运行。
2. 辅助功能权限是否开启。
3. Luma Translator 是否位于 `/Applications`。
4. 是否替换过应用或改变过签名身份。
5. 当前快捷键是否与其他应用冲突。

必要时删除辅助功能列表中的旧 Luma Translator，再重新授权。

### 其他用户无法打开 DMG

本地无签名 DMG 只适合自己测试。对外发布应使用 Developer ID 签名和 Apple 公证，不要让普通用户通过关闭安全设置或执行 `xattr` 绕过 Gatekeeper。

### 公证失败

查看 Apple 返回的详细日志：

```bash
xcrun notarytool history --keychain-profile luma-translator-notary-profile
xcrun notarytool log <submission-id> \
  --keychain-profile luma-translator-notary-profile
```

优先检查：

- 所有嵌套 Framework 和 XPC 服务是否已签名
- 是否启用了 hardened runtime
- 签名身份是否为 Developer ID Application
- Bundle ID 和版本号是否合法
- App 专用密码和 Team ID 是否正确
