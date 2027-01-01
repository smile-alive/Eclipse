public struct AutoLock: Sendable {
    private var lastUse: ContinuousClock.Instant
    private var isPaused = false

    public init(at now: ContinuousClock.Instant) {
        lastUse = now
    }

    public mutating func use(at now: ContinuousClock.Instant) {
        lastUse = now
    }

    public mutating func pause() {
        isPaused = true
    }

    public mutating func resume(at now: ContinuousClock.Instant) {
        isPaused = false
        lastUse = now
    }

    public func remaining(at now: ContinuousClock.Instant, limit: Duration?) -> Duration? {
        guard let limit, !isPaused else { return nil }
        return limit - (now - lastUse)
    }
}
