import Foundation
import LumaTranslatorCore

public enum MockTranslationStream {
    public static let defaultDelayNanoseconds: UInt64 = 150_000_000

    public static let chunks: [String] = [
        "这是一段模拟的流式翻译。",
        " 它会像真实的大语言模型一样，",
        " 按照短语逐步追加内容，",
        " 让悬浮面板随着新行出现而向下扩展。\n\n",
        "当文本继续增加时，窗口不会突然跳动；",
        " 它只在内容真正需要更多空间时调整底部边界。",
        " 顶部位置保持稳定，",
        " 因此用户的视觉焦点不会被打断。\n\n",
        "如果翻译结果足够长，",
        " 面板会达到最大高度。",
        " 达到最大高度之后，",
        " 后续内容会进入内部滚动区域，",
        " 而不是继续扩大窗口。\n\n",
        "默认情况下，",
        " 如果用户还停留在底部，",
        " 新内容会自动保持可见。",
        " 但如果用户向上滚动查看前文，",
        " 面板不会强行跳回底部。",
        " 这可以避免阅读时被持续生成的内容打断。\n\n",
        "右上角的置顶按钮用于把临时气泡变成保留窗口。",
        " 置顶后再次触发 mock 翻译时，",
        " 窗口会保持当前拖动后的位置，",
        " 同时高度回收到初始大小，",
        " 再开始新的流式输出。\n\n",
        "未置顶时再次触发，",
        " 面板会回到当前鼠标附近。",
        " 无论是否置顶，",
        " 用户都可以拖动这个面板，",
        " 用它模拟最终划词翻译窗口的工作方式。\n\n",
        "这段文本故意写得比较长，",
        " 用来覆盖增长、最大高度、滚动、自动贴底和用户阅读历史等状态。",
        " 当你看到这句话时，",
        " mock 流已经接近结束。\n\n",
        "为了让测试环境也能稳定触发滚动路径，",
        " 这里继续追加几段不会改变交互语义的说明文本。",
        " 它们描述同一个场景：内容持续生成，",
        " 面板先扩展到设计允许的边界，",
        " 然后把剩余文本留给内部滚动视图处理。\n\n",
        "测试可以用这段固定文本验证两件事：",
        " 一是流式分片的顺序不会因为异步任务而改变，",
        " 二是完整结果足够长，",
        " 能覆盖接近真实翻译输出时的布局压力。",
        " 这些句子不依赖网络、模型或系统语言设置，",
        " 因此每次运行都会产生相同的结果。\n\n",
        "当未来接入真实翻译服务时，",
        " 这个 mock 仍然可以作为本地预览和回归测试的稳定输入。",
        " 它让开发者无需等待远端响应，",
        " 就能观察窗口增长、滚动保持、用户手动滚动和重新开始翻译时的状态变化。",
        " 如果界面在这些固定分片下表现稳定，",
        " 后续替换数据来源时也更容易定位问题。",
    ]

    public static func make(delayNanoseconds: UInt64 = defaultDelayNanoseconds) -> AsyncStream<TranslationStreamEvent> {
        AsyncStream { continuation in
            let task = Task {
                for chunk in chunks {
                    if Task.isCancelled { break }
                    if delayNanoseconds > 0 {
                        try? await Task.sleep(nanoseconds: delayNanoseconds)
                    }
                    if Task.isCancelled { break }
                    continuation.yield(.token(chunk))
                }
                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}
