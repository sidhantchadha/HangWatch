import XCTest
@testable import HangWatch

final class FakeClock: StallClock {
    var time: TimeInterval = 0
    func now() -> TimeInterval { time }
    func advance(by delta: TimeInterval) { time += delta }
}

/// A pinger the test answers by hand, so stall durations are exact.
final class FakePinger: MainThreadPinger {
    private(set) var pingCount = 0
    private var completion: (() -> Void)?

    func ping(completion: @escaping () -> Void) {
        pingCount += 1
        self.completion = completion
    }

    func pong() {
        let completion = self.completion
        self.completion = nil
        completion?()
    }
}

final class StallDetectorTests: XCTestCase {
    private func makeDetector(
        clock: FakeClock, pinger: FakePinger
    ) -> StallDetector {
        StallDetector(
            configuration: StallDetectorConfiguration(threshold: 0.25, checkInterval: 0.05),
            clock: clock,
            pinger: pinger)
    }

    func testNoStallWhenPongIsFast() {
        let clock = FakeClock()
        let pinger = FakePinger()
        let detector = makeDetector(clock: clock, pinger: pinger)
        var stalls: [StallEvent] = []
        detector.onStall = { stalls.append($0) }

        detector.tick()            // ping sent at t=0
        clock.advance(by: 0.1)
        pinger.pong()              // answered in 100 ms
        detector.tick()            // next ping
        clock.advance(by: 0.05)
        pinger.pong()

        XCTAssertTrue(stalls.isEmpty)
        XCTAssertEqual(detector.recorder.statistics.count, 0)
        XCTAssertEqual(pinger.pingCount, 2)
    }

    func testStallRecordedWithExactDuration() {
        let clock = FakeClock()
        let pinger = FakePinger()
        let detector = makeDetector(clock: clock, pinger: pinger)
        var stalls: [StallEvent] = []
        detector.onStall = { stalls.append($0) }

        detector.tick()
        clock.advance(by: 0.5)
        pinger.pong()

        XCTAssertEqual(stalls.count, 1)
        XCTAssertEqual(stalls[0].duration, 0.5, accuracy: 1e-9)
        XCTAssertEqual(stalls[0].severity, .hang)
        XCTAssertEqual(detector.recorder.statistics.count, 1)
        XCTAssertEqual(detector.recorder.statistics.longestDuration, 0.5, accuracy: 1e-9)
    }

    func testEarlyWarningFiresOncePerStall() {
        let clock = FakeClock()
        let pinger = FakePinger()
        let detector = makeDetector(clock: clock, pinger: pinger)
        var warnings: [TimeInterval] = []
        detector.onEarlyWarning = { warnings.append($0) }

        detector.tick()
        clock.advance(by: 0.3)
        detector.tick()            // crosses threshold: warn
        clock.advance(by: 0.3)
        detector.tick()            // still stalled: no second warning
        detector.tick()
        XCTAssertEqual(warnings.count, 1)
        XCTAssertEqual(warnings[0], 0.3, accuracy: 1e-9)

        pinger.pong()
        detector.tick()            // new ping, warning re-arms
        clock.advance(by: 0.4)
        detector.tick()
        XCTAssertEqual(warnings.count, 2)
        pinger.pong()
    }

    func testBreadcrumbAttachedToStall() {
        let clock = FakeClock()
        let pinger = FakePinger()
        let detector = makeDetector(clock: clock, pinger: pinger)

        detector.breadcrumbs.mark("checkout tapped")
        detector.tick()
        clock.advance(by: 1.0)
        detector.breadcrumbs.mark("during the stall")
        pinger.pong()

        let event = detector.recorder.allEvents.first
        XCTAssertEqual(event?.breadcrumb, "checkout tapped")
        XCTAssertEqual(event?.severity, .hang)
    }

    func testDetectorRecoversAfterStall() {
        let clock = FakeClock()
        let pinger = FakePinger()
        let detector = makeDetector(clock: clock, pinger: pinger)

        detector.tick()
        clock.advance(by: 3.0)
        pinger.pong()
        XCTAssertEqual(detector.recorder.allEvents.first?.severity, .severe)

        detector.tick()
        clock.advance(by: 0.01)
        pinger.pong()
        XCTAssertEqual(detector.recorder.statistics.count, 1)
    }
}
