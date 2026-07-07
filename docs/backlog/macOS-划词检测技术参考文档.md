# macOS 跨应用划词检测技术参考文档

> 基于 PopClip (Pilotmoon Software) 逆向工程分析整理，供在其他项目中实现类似功能参考。

---

## 目录

1. [整体架构](#1-整体架构)
2. [前置条件：Accessibility 权限](#2-前置条件accessibility-权限)
3. [全局鼠标事件监控](#3-全局鼠标事件监控)
4. [光标类型检测](#4-光标类型检测)
5. [Accessibility API 获取选中文本](#5-accessibility-api-获取选中文本)
6. [浏览器特殊处理](#6-浏览器特殊处理)
7. [策略系统：何时触发弹窗](#7-策略系统何时触发弹窗)
8. [完整流程串联](#8-完整流程串联)
9. [关键 API 速查表](#9-关键-api-速查表)
10. [已知限制与兼容性问题](#10-已知限制与兼容性问题)

---

## 1. 整体架构

### 双进程模型

```
┌─────────────────────────────────────────────────────┐
│              PopClipEventMonitor (辅助进程)           │
│                                                     │
│  职责: 全局鼠标/键盘事件监控                           │
│  方式: NSEvent addGlobalMonitorForEventsMatchingMask │
│  通信: NSMachPort → 主进程                           │
└───────────────────────┬─────────────────────────────┘
                        │ 事件转发
                        ▼
┌─────────────────────────────────────────────────────┐
│                 PopClip (主进程)                      │
│                                                     │
│  职责: AX API 调用、策略决策、UI 弹窗                  │
│  核心类: NMUIElement (AX 元素封装)                    │
└─────────────────────────────────────────────────────┘
```

**为什么需要双进程？**

- macOS 的全局事件监控 (`addGlobalMonitorForEventsMatchingMask:`) 要求应用处于运行状态
- 将事件监控放在独立辅助进程中，可以：
  - 降低主进程复杂度
  - 辅助进程可以以不同权限运行
  - 主进程崩溃不影响事件监控

### 核心数据流

```
mouseUp 事件
    │
    ▼
① 记录鼠标按下状态 (位置、剪贴板 changeCount)
    │
    ▼
② 延迟过滤 (FilterDelay=75ms, FilterDistance=40px)
    │
    ▼
③ 光标类型检查 (beam/arrow/pointing-hand)
    │
    ▼
④ AX API 获取选中文本
    │
    ▼
⑤ 策略引擎决策 (应用/控件/光标/触发方式)
    │
    ▼
⑥ 显示弹窗 / 忽略
```

---

## 2. 前置条件：Accessibility 权限

### 检查权限

```objc
// 检查当前进程是否已获得 Accessibility 权限
Boolean trusted = AXIsProcessTrusted();

// 带提示的检查（会弹出系统设置引导）
NSDictionary *options = @{(__bridge id)kAXTrustedCheckOptionPrompt: @YES};
Boolean trusted = AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
```

### Info.plist 声明

```xml
<key>NSAppleEventsUsageDescription</key>
<string>用于获取其他应用中的选中文本</string>
```

### Entitlements

```xml
<key>com.apple.security.automation.apple-events</key>
<true/>
```

> **注意**：Accessibility 权限需要用户在"系统设置 → 隐私与安全 → 辅助功能"中手动授权。这是系统级限制，无法绕过。

---

## 3. 全局鼠标事件监控

### 方案 A：直接监控（主进程内）

```objc
// 监控鼠标抬起事件
id monitor = [NSEvent addGlobalMonitorForEventsMatchingMask:
    (NSEventMaskLeftMouseUp | NSEventMaskLeftMouseDown)
    handler:^(NSEvent *event) {
        if (event.type == NSEventTypeLeftMouseDown) {
            // 记录按下状态
            self.mouseDownPoint = event.locationInWindow;
            self.mouseDownChangeCount = [[NSPasteboard generalPasteboard] changeCount];
        }
        else if (event.type == NSEventTypeLeftMouseUp) {
            // 延迟后检测选中文本
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 75 * NSEC_PER_MSEC),
                           dispatch_get_main_queue(), ^{
                [self checkForSelectedText];
            });
        }
    }];
```

### 方案 B：双进程监控（推荐）

**辅助进程端：**

```objc
// PopClipEventMonitor 中
- (void)startMonitoring {
    self.monitor = [NSEvent addGlobalMonitorForEventsMatchingMask:
        (NSEventMaskLeftMouseUp | NSEventMaskLeftMouseDown |
         NSEventMaskFlagsChanged)
        handler:^(NSEvent *event) {
            // 通过 MachPort 将事件信息发送给主进程
            [self sendEventToMainProcess:event];
        }];
}

- (void)sendEventToMainProcess:(NSEvent *)event {
    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:event];
    NSPortMessage *message = [[NSPortMessage alloc]
        initWithSendPort:self.sendPort
        receivePort:self.receivePort
        components:@[data]];
    message.msgid = event.type;
    [message sendBeforeDate:[NSDate distantFuture]];
}
```

**主进程端：**

```objc
- (void)handleMachMessage:(void *)msg {
    // 接收辅助进程转发的事件
    [self handleEventFromMonitor:event];
}
```

### 关键参数

| 参数 | 建议值 | 说明 |
|------|--------|------|
| 延迟 (FilterDelay) | 75ms | mouseUp 后等待时间，过滤误触 |
| 距离 (FilterDistance) | 40px | mouseDown 到 mouseUp 的最小距离 |
| AX 超时 (ElementTimeout) | 0.3s | 单次 AX API 调用超时 |
| 搜索深度 (TextControlSearchDepth) | 5 | 向上遍历父元素的层数 |
| 搜索上限 (TextControlSearchLimit) | 100 | 最多检查的元素数量 |

---

## 4. 光标类型检测

在调用 AX API 之前，先检查光标类型可以大幅减少不必要的开销。

### 原理

macOS 中不同光标有不同的位图哈希。PopClip 维护了一个**光标哈希 → 类型**的映射表：

| 光标类型 | 含义 | 是否触发 |
|----------|------|----------|
| beam | I-beam 文本选择光标 | ✅ 主要触发条件 |
| arrow | 箭头光标 | ⚠️ 仅特定应用 |
| pointing-hand | 手型光标 | ⚠️ 仅特定应用 |
| resize | 调整大小 | ❌ 不触发 |
| other | 其他 | ❌ 不触发 |

### 实现思路

```objc
// 获取当前光标图像并计算哈希
NSCursor *currentCursor = [NSCursor currentSystemCursor];
NSImage *cursorImage = [currentCursor image];
NSData *imageData = [cursorImage TIFFRepresentation];
NSString *hash = [self computeHash:imageData];

// 查表判断光标类型
NSString *cursorType = self.cursorHashMap[hash];
if (![cursorType containsString:@"beam"]) {
    return; // 不是文本选择光标，跳过
}
```

### 简化方案

如果不想维护光标哈希表，可以用更简单的方式：

```objc
// 获取当前光标，直接比较类型
NSCursor *cursor = [NSCursor currentSystemCursor];
if (cursor != [NSCursor IBeamCursor] &&
    cursor != [NSCursor IBeamCursorForVerticalLayout]) {
    return; // 不是 I-beam 光标
}
```

> **注意**：某些应用（如浏览器）在网页内容区域也会显示 beam 光标，但实际选中的可能是链接等非文本元素，需要配合 AX Role 判断。

---

## 5. Accessibility API 获取选中文本

### 5.1 核心概念

```
System Wide Element (系统级)
    │
    ├── Application Element (应用级，由 pid 创建)
    │       │
    │       ├── Focused UI Element (焦点元素)
    │       │       │
    │       │       ├── AXRole: AXTextArea / AXTextField / AXStaticText / AXWebArea
    │       │       ├── AXSelectedText: "选中的文本"
    │       │       └── AXValue: 完整文本内容
    │       │
    │       └── Window Element (窗口元素)
    │
    └── Element At Position (指定坐标处的元素)
```

### 5.2 获取当前前台应用的 PID

```objc
// 方法 1：通过 NSWorkspace
NSRunningApplication *frontApp = [[NSWorkspace sharedWorkspace] frontmostApplication];
pid_t pid = frontApp.processIdentifier;

// 方法 2：通过 AX API
AXUIElement systemWide = AXUIElementCreateSystemWide();
AXUIElement appElement;
AXUIElementCopyAttributeValue(systemWide,
    kAXFocusedApplicationAttribute, (CFTypeRef *)&appElement);
```

### 5.3 获取选中文本（标准路径）

```objc
#import <ApplicationServices/ApplicationServices.h>

- (NSString *)getSelectedText {
    // 1. 获取前台应用
    NSRunningApplication *frontApp =
        [[NSWorkspace sharedWorkspace] frontmostApplication];
    pid_t pid = frontApp.processIdentifier;

    // 2. 创建应用级 AX 元素
    AXUIElement appElement = AXUIElementCreateApplication(pid);

    // 3. 获取焦点元素
    AXUIElement focusedElement = NULL;
    AXError error = AXUIElementCopyAttributeValue(
        appElement,
        kAXFocusedUIElementAttribute,  // "AXFocusedUIElement"
        (CFTypeRef *)&focusedElement);

    if (error != kAXErrorSuccess) {
        CFRelease(appElement);
        return nil;
    }

    // 4. 获取选中文本
    CFTypeRef selectedText = NULL;
    error = AXUIElementCopyAttributeValue(
        focusedElement,
        CFSTR("AXSelectedText"),  // 或 kAXSelectedTextAttribute
        &selectedText);

    NSString *result = nil;
    if (error == kAXErrorSuccess && selectedText &&
        CFGetTypeID(selectedText) == CFStringGetTypeID()) {
        result = (__bridge_transfer NSString *)selectedText;
    }

    CFRelease(focusedElement);
    CFRelease(appElement);
    return result;
}
```

### 5.4 获取选中文本（带控件搜索）

有些应用的焦点元素不是直接的文本控件，需要向上遍历查找：

```objc
- (NSString *)getSelectedTextWithSearch {
    pid_t pid = [[[NSWorkspace sharedWorkspace] frontmostApplication]
                 processIdentifier];
    AXUIElement appElement = AXUIElementCreateApplication(pid);

    // 获取焦点元素
    AXUIElement focusedElement = NULL;
    AXUIElementCopyAttributeValue(appElement,
        kAXFocusedUIElementAttribute, (CFTypeRef *)&focusedElement);

    if (!focusedElement) {
        CFRelease(appElement);
        return nil;
    }

    // 检查当前元素是否是文本控件
    NSString *result = [self selectedTextFromElement:focusedElement];
    if (result.length > 0) {
        CFRelease(focusedElement);
        CFRelease(appElement);
        return result;
    }

    // 向上遍历查找文本控件（最多 5 层）
    AXUIElement currentElement = focusedElement;
    CFRetain(currentElement);
    for (int depth = 0; depth < 5; depth++) {
        AXUIElement parent = NULL;
        AXError err = AXUIElementCopyAttributeValue(
            currentElement,
            kAXParentAttribute,
            (CFTypeRef *)&parent);

        if (err != kAXErrorSuccess || !parent) break;

        result = [self selectedTextFromElement:parent];
        if (result.length > 0) {
            CFRelease(parent);
            CFRelease(currentElement);
            CFRelease(focusedElement);
            CFRelease(appElement);
            return result;
        }

        CFRelease(currentElement);
        currentElement = parent;
    }

    CFRelease(currentElement);
    CFRelease(focusedElement);
    CFRelease(appElement);
    return nil;
}

- (NSString *)selectedTextFromElement:(AXUIElement)element {
    CFTypeRef role = NULL;
    AXUIElementCopyAttributeValue(element, kAXRoleAttribute, &role);

    // 检查是否是文本控件
    NSArray *textRoles = @[@"AXTextField", @"AXTextArea",
                           @"AXStaticText", @"AXComboBox"];
    if (!role || ![textRoles containsObject:(__bridge NSString *)role]) {
        if (role) CFRelease(role);
        return nil;
    }
    CFRelease(role);

    // 获取选中文本
    CFTypeRef selectedText = NULL;
    AXError error = AXUIElementCopyAttributeValue(
        element, CFSTR("AXSelectedText"), &selectedText);

    if (error == kAXErrorSuccess && selectedText &&
        CFGetTypeID(selectedText) == CFStringGetTypeID()) {
        NSString *text = (__bridge_transfer NSString *)selectedText;
        if (text.length > 0) return text;
    }

    return nil;
}
```

### 5.5 获取指定坐标处元素的选中文本

当鼠标在特定位置抬起时，可以获取该坐标处的元素：

```objc
- (NSString *)getSelectedTextAtPoint:(CGPoint)point {
    AXUIElement systemWide = AXUIElementCreateSystemWide();
    AXUIElement elementAtPoint = NULL;

    AXError error = AXUIElementCopyElementAtPosition(
        systemWide, point.x, point.y, &elementAtPoint);

    if (error != kAXErrorSuccess || !elementAtPoint) {
        CFRelease(systemWide);
        return nil;
    }

    // 从该元素获取选中文本
    NSString *text = [self selectedTextFromElement:elementAtPoint];

    CFRelease(elementAtPoint);
    CFRelease(systemWide);
    return text;
}
```

### 5.6 AX Element 属性速查

| 属性名 | 类型 | 说明 |
|--------|------|------|
| `AXRole` | NSString | 元素角色 (AXTextField, AXTextArea, AXStaticText, AXWebArea...) |
| `AXSubrole` | NSString | 子角色 |
| `AXValue` | NSString | 元素的值（完整文本内容） |
| `AXSelectedText` | NSString | 当前选中的文本 |
| `AXSelectedTextRange` | NSValue (CFRange) | 选中文本的范围 |
| `AXSelectedTextMarkerRange` | opaque | 选中文本标记范围（用于 WebArea） |
| `AXFocusedUIElement` | AXUIElement | 当前焦点元素 |
| `AXFocusedApplication` | AXUIElement | 当前焦点应用 |
| `AXChildren` | NSArray | 子元素列表 |
| `AXParent` | 父元素 | 父元素 |
| `AXTitle` | NSString | 元素标题 |
| `AXEnabled` | NSNumber (BOOL) | 是否启用 |
| `AXWindow` | AXUIElement | 所属窗口 |

### 5.7 使用 Observer 监听文本变化

如果需要实时监听某个应用的文本选择变化（而非仅在鼠标抬起时检查）：

```objc
static void selectionChangedCallback(
    AXObserverRef observer,
    AXUIElementRef element,
    CFStringRef notification,
    void *refcon)
{
    // 文本选择发生变化
    CFTypeRef selectedText = NULL;
    AXUIElementCopyAttributeValue(element, CFSTR("AXSelectedText"),
                                   &selectedText);
    if (selectedText) {
        NSString *text = (__bridge_transfer NSString *)selectedText;
        NSLog(@"选中文本: %@", text);
    }
}

- (void)observeApplication:(pid_t)pid {
    AXObserverRef observer = NULL;
    AXError err = AXObserverCreate(pid, selectionChangedCallback,
                                    &observer);
    if (err != kAXErrorSuccess) return;

    AXUIElement appElement = AXUIElementCreateApplication(pid);

    // 注册 AXSelectedTextChanged 通知
    AXObserverAddNotification(observer, appElement,
        CFSTR("AXSelectedTextChanged"), NULL);

    // 将 Observer 加入 RunLoop
    CFRunLoopAddSource(
        CFRunLoopGetCurrent(),
        AXObserverGetRunLoopSource(observer),
        kCFRunLoopDefaultMode);

    // 保存 observer 引用，后续需要 remove 并 release
    self.observer = observer;
    self.appElement = appElement;
}
```

> **注意**：Observer 方案需要为每个目标应用单独创建。对于"划词工具"场景，鼠标抬起后主动查询更高效。

---

## 6. 浏览器特殊处理

浏览器的网页内容渲染在 `AXWebArea` 中，标准的 `AXSelectedText` 可能不支持或返回空值。需要特殊处理。

### 6.1 WebArea 判断

```objc
- (BOOL)isInsideWebArea:(AXUIElement)element {
    AXUIElement current = element;
    CFRetain(current);

    for (int i = 0; i < 5; i++) {
        CFTypeRef role = NULL;
        AXUIElementCopyAttributeValue(current, kAXRoleAttribute, &role);

        if (role && CFStringCompare(role, CFSTR("AXWebArea"), 0)
            == kCFCompareEqualTo) {
            CFRelease(role);
            CFRelease(current);
            return YES;
        }
        if (role) CFRelease(role);

        AXUIElement parent = NULL;
        AXUIElementCopyAttributeValue(current, kAXParentAttribute,
                                       (CFTypeRef *)&parent);
        CFRelease(current);
        current = parent;
        if (!current) break;
    }

    if (current) CFRelease(current);
    return NO;
}
```

### 6.2 从 WebArea 获取选中文本

```objc
- (NSString *)selectedTextFromWebArea:(AXUIElement)webArea {
    // 方法 1：直接获取 AXSelectedText
    CFTypeRef text = NULL;
    AXError err = AXUIElementCopyAttributeValue(
        webArea, CFSTR("AXSelectedText"), &text);

    if (err == kAXErrorSuccess && text) {
        return (__bridge_transfer NSString *)text;
    }

    // 方法 2：使用参数化属性获取文本范围
    CFTypeRef markerRange = NULL;
    err = AXUIElementCopyAttributeValue(
        webArea, CFSTR("AXSelectedTextMarkerRange"), &markerRange);

    if (err == kAXErrorSuccess && markerRange) {
        // 通过 marker range 获取文本
        CFTypeRef rangeValue = NULL;
        err = AXUIElementCopyParameterizedAttributeValue(
            webArea,
            CFSTR("AXStringForTextMarkerRange"),
            markerRange,
            &rangeValue);

        CFRelease(markerRange);
        if (err == kAXErrorSuccess && rangeValue) {
            return (__bridge_transfer NSString *)rangeValue;
        }
    }

    return nil;
}
```

### 6.3 AppleScript 补充方案

对于某些浏览器，可以通过 AppleScript 获取选中文本：

```objc
- (NSString *)getSelectedTextViaAppleScript:(NSString *)browserBundleID {
    NSString *script = nil;

    if ([browserBundleID containsString:@"Safari"]) {
        script = @"tell application \"Safari\"\n"
                  "  set selectedText to do JavaScript "
                  "\"window.getSelection().toString()\" in document\n"
                  "  return selectedText\n"
                  "end tell";
    }
    else if ([browserBundleID containsString:@"Chrome"] ||
             [browserBundleID containsString:@"Chromium"]) {
        script = @"tell application \"Google Chrome\"\n"
                  "  set selectedText to execute active tab javascript "
                  "\"window.getSelection().toString()\"\n"
                  "  return selectedText\n"
                  "end tell";
    }

    if (!script) return nil;

    NSAppleScript *appleScript = [[NSAppleScript alloc]
        initWithSource:script];
    NSDictionary *error = nil;
    NSAppleEventDescriptor *result =
        [appleScript executeAndReturnError:&error];

    if (error || !result) return nil;
    return [result stringValue];
}
```

### 6.4 浏览器识别

```objc
typedef NS_ENUM(NSInteger, BrowserType) {
    BrowserTypeUnknown,
    BrowserTypeSafari,
    BrowserTypeChromium,  // Chrome, Edge, Brave, Opera, Vivaldi...
    BrowserTypeFirefox,
    BrowserTypeArc,
};

- (BrowserType)browserTypeForBundleID:(NSString *)bundleID {
    // Safari 系
    if ([bundleID isEqualToString:@"com.apple.Safari"] ||
        [bundleID isEqualToString:@"com.apple.SafariTechnologyPreview"]) {
        return BrowserTypeSafari;
    }
    // Chromium 系
    NSArray *chromiumIDs = @[
        @"com.google.Chrome",
        @"com.brave.Browser",
        @"com.microsoft.edgemac",
        @"com.vivaldi.Vivaldi",
        @"com.operasoftware.Opera",
    ];
    for (NSString *cid in chromiumIDs) {
        if ([bundleID isEqualToString:cid]) return BrowserTypeChromium;
    }
    // Firefox 系
    if ([bundleID containsString:@"firefox"]) return BrowserTypeFirefox;
    // Arc
    if ([bundleID isEqualToString:@"company.thebrowser.Browser"]) {
        return BrowserTypeArc;
    }
    return BrowserTypeUnknown;
}
```

---

## 7. 策略系统：何时触发弹窗

### 7.1 按控件角色过滤

```objc
// 应该触发的文本角色
NSArray *textRoles = @[
    @"AXTextField",
    @"AXTextArea",
    @"AXStaticText",
    @"AXComboBox",
];

// 不应该触发的角色（按钮、菜单、滑块等）
NSArray *blockedRoles = @[
    @"AXButton", @"AXCheckBox", @"AXColorWell",
    @"AXDateField", @"AXDisclosureTriangle",
    @"AXMenu", @"AXMenuBar", @"AXMenuBarItem",
    @"AXMenuButton", @"AXMenuItem",
    @"AXPopUpButton", @"AXRadioButton",
    @"AXScrollBar", @"AXSlider",
    @"AXTimeField", @"AXToolbar",
    @"AXValueIndicator",
];
```

### 7.2 按触发方式分类

| 触发方式 | 说明 | 适用场景 |
|----------|------|----------|
| drag | 拖拽选择文本 | 最常见，所有文本控件 |
| shift | Shift+Click 扩展选区 | 需检测 Shift 键状态 |
| multi | 双击/三击选择 | 需检测点击次数 |
| single | 单击 | 仅地址栏等特殊场景 |
| hold | 长按选择 | 移动端风格，macOS 较少见 |

### 7.3 按应用分类的特殊策略

```objc
// 需要用剪贴板方式获取文本的应用
// （AX API 无法正确获取选中文本）
NSArray *grabPasteboardApps = @[
    @"net.sourceforge.skim-app.skim",   // Skim PDF
    @"md.obsidian",                      // Obsidian
    @"com.evernote.Evernote",            // Evernote
];

// 需要用键盘模拟方式获取文本的应用
NSArray *grabKeyboardApps = @[
    @"com.evernote.Evernote",
    @"com.1password.1password",
    @"com.jetbrains.*",
    @"com.figma.Desktop",
];

// 不兼容的应用（完全跳过）
NSArray *incompatibleApps = @[
    @"com.adobe.*",
    @"com.amazon.Kindle",
    @"com.apple.dock",
    @"com.parallels.*",
    @"com.vmware.*",
    @"com.unity3d.*",
    @"org.vim.MacVim",
];
```

### 7.4 剪贴板方式获取文本（回退方案）

当 AX API 无法获取选中文本时，可以模拟 Cmd+C 来获取：

```objc
- (NSString *)getSelectedTextViaPasteboard {
    // 记录当前剪贴板
    NSPasteboard *pb = [NSPasteboard generalPasteboard];
    long long beforeCount = [pb changeCount];
    NSString *beforeText = [pb stringForType:NSPasteboardTypeString];

    // 模拟 Cmd+C
    CGEventSourceRef source = CGEventSourceCreate(
        kCGEventSourceStateHIDSystemState);

    CGEventRef keyDown = CGEventCreateKeyboardEvent(source, 8, true);  // 8 = 'C'
    CGEventRef keyUp = CGEventCreateKeyboardEvent(source, 8, false);

    CGEventSetFlags(keyDown, kCGEventFlagMaskCommand);
    CGEventSetFlags(keyUp, kCGEventFlagMaskCommand);

    CGEventPost(kCGAnnotatedSessionEventTap, keyDown);
    CGEventPost(kCGAnnotatedSessionEventTap, keyUp);

    CFRelease(keyDown);
    CFRelease(keyUp);
    CFRelease(source);

    // 等待剪贴板更新
    [NSThread sleepForTimeInterval:0.05];

    // 读取新内容
    NSString *selectedText = [pb stringForType:NSPasteboardTypeString];

    // 恢复剪贴板（如果内容是新获取的）
    if ([pb changeCount] != beforeCount) {
        // 延迟恢复，让用户的应用有时间处理
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC),
                       dispatch_get_main_queue(), ^{
            if (beforeText) {
                [pb clearContents];
                [pb setString:beforeText forType:NSPasteboardTypeString];
            }
        });
    }

    // 过滤：如果剪贴板内容没变，说明没有选中文本
    if ([pb changeCount] == beforeCount) return nil;

    return selectedText;
}
```

> **警告**：此方法会**短暂修改剪贴板内容**，有数据丢失风险。仅作为最后手段使用。

---

## 8. 完整流程串联

### 主流程伪代码

```objc
- (void)handleMouseUp:(NSEvent *)event {
    // ===== 阶段 1: 距离过滤 =====
    CGFloat distance = hypot(event.locationInWindow.x - self.mouseDownPoint.x,
                             event.locationInWindow.y - self.mouseDownPoint.y);
    if (distance < 40) return;  // 点击而非拖选

    // ===== 阶段 2: 延迟去抖 =====
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 75 * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{
        [self checkAndShowPopup:event];
    });
}

- (void)checkAndShowPopup:(NSEvent *)event {
    // ===== 阶段 3: 获取前台应用 =====
    NSRunningApplication *frontApp =
        [[NSWorkspace sharedWorkspace] frontmostApplication];
    NSString *bundleID = frontApp.bundleIdentifier;

    // 检查是否是不兼容应用
    if ([self isIncompatibleApp:bundleID]) return;

    // ===== 阶段 4: 光标类型检查 =====
    // 简化版：直接检查是否是 I-beam 光标
    NSCursor *cursor = [NSCursor currentSystemCursor];
    BOOL isBeamCursor = (cursor == [NSCursor IBeamCursor] ||
                         cursor == [NSCursor IBeamCursorForVerticalLayout]);

    if (!isBeamCursor && ![self isLenientApp:bundleID]) {
        return;  // 不是文本选择光标，且不是宽松应用
    }

    // ===== 阶段 5: 获取选中文本 =====
    NSString *selectedText = nil;
    pid_t pid = frontApp.processIdentifier;

    // 5a: 尝试 AX API
    selectedText = [self getSelectedTextForPID:pid];

    // 5b: 如果是浏览器的 WebArea，尝试专用方法
    if (!selectedText && [self isBrowserApp:bundleID]) {
        selectedText = [self getSelectedTextFromBrowser:bundleID];
    }

    // 5c: 最后手段：剪贴板方式
    if (!selectedText && [self isGrabPasteboardApp:bundleID]) {
        selectedText = [self getSelectedTextViaPasteboard];
    }

    // ===== 阶段 6: 验证 =====
    if (!selectedText || selectedText.length == 0) return;
    if (selectedText.length > 10000) {
        selectedText = [selectedText substringToIndex:10000];  // 截断过长文本
    }

    // ===== 阶段 7: 显示弹窗 =====
    [self showPopupWithText:selectedText atPoint:event.locationInWindow];
}
```

---

## 9. 关键 API 速查表

### Accessibility API (ApplicationServices.framework)

| 函数 | 说明 |
|------|------|
| `AXIsProcessTrusted()` | 检查是否已获得 AX 权限 |
| `AXIsProcessTrustedWithOptions(opts)` | 带提示的权限检查 |
| `AXUIElementCreateSystemWide()` | 创建系统级元素 |
| `AXUIElementCreateApplication(pid)` | 创建应用级元素 |
| `AXUIElementCopyElementAtPosition(x, y, &elem)` | 获取坐标处元素 |
| `AXUIElementCopyAttributeValue(elem, attr, &value)` | 读取属性 |
| `AXUIElementCopyParameterizedAttributeValue(elem, param, paramVal, &result)` | 读取参数化属性 |
| `AXUIElementCopyAttributeNames(elem, &names)` | 获取所有属性名 |
| `AXUIElementIsAttributeSettable(elem, attr, &settable)` | 检查属性是否可写 |
| `AXUIElementSetAttributeValue(elem, attr, value)` | 写入属性 |
| `AXObserverCreate(pid, callback, &observer)` | 创建通知观察者 |
| `AXObserverAddNotification(obs, elem, notif, refcon)` | 注册通知 |
| `AXObserverRemoveNotification(obs, elem, notif)` | 移除通知 |
| `AXObserverGetRunLoopSource(observer)` | 获取 RunLoop 源 |

### NSEvent 全局监控

| 方法 | 说明 |
|------|------|
| `+[NSEvent addGlobalMonitorForEventsMatchingMask:handler:]` | 监控全局事件（非本应用） |
| `+[NSEvent addLocalMonitorForEventsMatchingMask:handler:]` | 监控本应用事件 |
| `NSEventMaskLeftMouseUp` | 鼠标左键抬起 |
| `NSEventMaskLeftMouseDown` | 鼠标左键按下 |
| `NSEventMaskFlagsChanged` | 修饰键变化（Shift/Option/Cmd） |
| `NSEventMaskRightMouseUp` | 右键抬起 |

### NSWorkspace

| 方法/属性 | 说明 |
|-----------|------|
| `frontmostApplication` | 当前前台应用 |
| `runningApplications` | 所有运行中的应用 |
| `didActivateApplicationNotification` | 应用切换通知 |

---

## 10. 已知限制与兼容性问题

### 不支持 AX API 的应用

- Electron 应用（部分）：某些 Electron 应用的 `AXSelectedText` 返回空
- Java 应用：Swing/JavaFX 的 AX 支持不完整
- Qt 应用：部分 Qt 应用的文本控件不暴露 `AXSelectedText`
- 游戏：全屏游戏通常不暴露 AX 元素

### 特殊情况

| 应用 | 问题 | 解决方案 |
|------|------|----------|
| Safari 网页 | AX WebArea 的选中文本可能为空 | 使用 AppleScript `window.getSelection()` |
| Chrome DevTools | 开发者工具面板 AX 支持有限 | 跳过或使用剪贴板方式 |
| PDF 阅读器 | PDF 内容不是标准 AX 文本控件 | 使用剪贴板方式 |
| Electron 应用 | AX 属性不完整 | 使用剪贴板方式 |
| 密码管理器 | 安全字段隐藏文本 | 跳过 |

### 权限问题

- macOS 首次运行需要用户手动授权辅助功能权限
- 从 macOS 10.15 (Catalina) 开始，还需要屏幕录制权限才能截取屏幕内容
- macOS 12+ 的隐私保护更严格，部分 AX 属性可能受限

### 性能注意事项

- AX API 调用是**同步阻塞**的，设置超时（`AXUIElementSetMessagingTimeout`）很重要
- 不要在主线程上进行大量 AX API 调用
- 缓存已知应用的 PID → AX 元素映射，避免重复创建
- 光标检查比 AX API 调用快得多，应作为第一道过滤

```objc
// 设置 AX API 超时（秒）
AXUIElementSetMessagingTimeout(element, 0.3);
```

---

## 附录 A：最小可行实现 (MVP)

如果只需要实现最基本的划词检测功能：

```objc
#import <ApplicationServices/ApplicationServices.h>

@interface SelectionDetector : NSObject
@property (nonatomic, strong) id mouseMonitor;
@end

@implementation SelectionDetector

- (void)start {
    self.mouseMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:
        NSEventMaskLeftMouseUp handler:^(NSEvent *event) {
        dispatch_after(
            dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC),
            dispatch_get_main_queue(), ^{
            NSString *text = [self getSelectedText];
            if (text.length > 0) {
                NSLog(@"选中文本: %@", text);
                // 在这里触发你的弹窗/操作
            }
        });
    }];
}

- (NSString *)getSelectedText {
    // 获取前台应用 PID
    pid_t pid = [[[NSWorkspace sharedWorkspace] frontmostApplication]
                 processIdentifier];

    // 创建 AX 元素
    AXUIElement app = AXUIElementCreateApplication(pid);
    AXUIElement element = NULL;
    AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute,
                                   (CFTypeRef *)&element);
    if (!element) { CFRelease(app); return nil; }

    // 获取选中文本
    CFTypeRef text = NULL;
    AXUIElementCopyAttributeValue(element, CFSTR("AXSelectedText"), &text);

    CFRelease(element);
    CFRelease(app);

    if (text && CFGetTypeID(text) == CFStringGetTypeID()) {
        return (__bridge_transfer NSString *)text;
    }
    if (text) CFRelease(text);
    return nil;
}

- (void)stop {
    [NSEvent removeMonitor:self.mouseMonitor];
}

@end
```

> 这个最小实现约 40 行代码，能覆盖 80% 的常见场景（标准文本框、网页文本等）。对于更复杂的应用，参考上面的完整策略系统。

---

## 附录 B：需要链接的框架

```
ApplicationServices.framework  — AX API (ApplicationServices/AXUIElement.h)
Cocoa.framework                — NSEvent, NSWorkspace, NSPasteboard
Carbon.framework               — 部分旧 API 支持
ScriptingBridge.framework      — AppleScript 桥接（浏览器场景）
```

如果使用 Swift，需要 `import ApplicationServices`。
