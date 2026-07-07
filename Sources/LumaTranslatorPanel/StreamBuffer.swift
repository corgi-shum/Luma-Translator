import Foundation

@MainActor
public final class StreamBuffer {
    public let tickInterval: TimeInterval
    public let targetWaterLevel: Int
    public let minReleasePerTick: Int
    public let maxReleasePerTick: Int
    public let baseRelease: Int
    public let adjustmentDivisor: Int

    public private(set) var bufferedCharacterCount: Int = 0
    private var charBuffer: [Character] = []
    private var isFinished = false
    private var timer: Timer?

    public var onRelease: ((String) -> Void)?
    public var onFinish: (() -> Void)?

    public init(
        tickInterval: TimeInterval = 0.04,
        targetWaterLevel: Int = 40,
        minReleasePerTick: Int = 1,
        maxReleasePerTick: Int = 8,
        baseRelease: Int = 2,
        adjustmentDivisor: Int = 10
    ) {
        self.tickInterval = tickInterval
        self.targetWaterLevel = targetWaterLevel
        self.minReleasePerTick = minReleasePerTick
        self.maxReleasePerTick = maxReleasePerTick
        self.baseRelease = baseRelease
        self.adjustmentDivisor = adjustmentDivisor
    }

    public func enqueue(_ chunk: String) {
        charBuffer.append(contentsOf: chunk)
        bufferedCharacterCount = charBuffer.count
    }

    public func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: tickInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
        charBuffer.removeAll()
        bufferedCharacterCount = 0
        isFinished = false
    }

    public func markFinished() {
        isFinished = true
    }

    public func manualTick() {
        tick()
    }

    private func tick() {
        guard !charBuffer.isEmpty else {
            if isFinished {
                stop()
                onFinish?()
            }
            return
        }

        let excess = charBuffer.count - targetWaterLevel
        let adjustment = excess / adjustmentDivisor
        let requested = max(minReleasePerTick, min(maxReleasePerTick, baseRelease + adjustment))
        let actual = min(requested, charBuffer.count)

        let released = String(charBuffer.prefix(actual))
        charBuffer.removeFirst(actual)
        bufferedCharacterCount = charBuffer.count

        onRelease?(released)
    }
}
