import Testing

@testable import EclipseCore

struct AutoLockTests {
    private let start = ContinuousClock.now
    private let limit = Duration.seconds(300)

    @Test func locksExactlyAtTheLimit() {
        let lock = AutoLock(at: start)
        #expect(lock.remaining(at: start + .seconds(299), limit: limit) == .seconds(1))
        #expect(lock.remaining(at: start + .seconds(300), limit: limit) == .zero)
    }

    @Test func usingItRestartsTheCountdown() {
        var lock = AutoLock(at: start)
        lock.use(at: start + .seconds(299))
        #expect(lock.remaining(at: start + .seconds(300), limit: limit) == .seconds(299))
    }

    @Test func pausingStopsTheCountdownAndResumingRestartsIt() {
        var lock = AutoLock(at: start)
        lock.pause()
        lock.use(at: start + .seconds(10))
        #expect(lock.remaining(at: start + .seconds(3600), limit: limit) == nil)
        lock.resume(at: start + .seconds(3600))
        #expect(lock.remaining(at: start + .seconds(3600), limit: limit) == limit)
    }

    @Test func wakingAfterTheLimitIsOverdue() throws {
        let lock = AutoLock(at: start)
        let remaining = try #require(lock.remaining(at: start + .seconds(8 * 3600), limit: limit))
        #expect(remaining < .zero)
    }

    @Test func neverLocksWithoutALimit() {
        #expect(AutoLock(at: start).remaining(at: start + .seconds(30 * 86400), limit: nil) == nil)
    }

    @Test func changingTheLimitKeepsTheTimeAlreadyPassed() {
        let lock = AutoLock(at: start)
        #expect(lock.remaining(at: start + .seconds(120), limit: .seconds(60)) == .seconds(-60))
        #expect(lock.remaining(at: start + .seconds(120), limit: limit) == .seconds(180))
    }
}
