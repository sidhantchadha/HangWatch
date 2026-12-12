import XCTest
@testable import HangWatch

final class StallRecorderTests: XCTestCase {
    private func event(duration: TimeInterval) -> StallEvent {
        StallEvent(startedAt: 0, duration: duration, threshold: 0.25, breadcrumb: nil)
    }

    func testStatistics() {
        let recorder = StallRecorder()
        [0.3, 0.5, 1.0, 2.0].forEach { recorder.record(event(duration: $0)) }
        let stats = recorder.statistics
        XCTAssertEqual(stats.count, 4)
        XCTAssertEqual(stats.totalDuration, 3.8, accuracy: 1e-9)
        XCTAssertEqual(stats.longestDuration, 2.0, accuracy: 1e-9)
        XCTAssertEqual(stats.meanDuration, 0.95, accuracy: 1e-9)
        // rank = 0.95 * 3 = 2.85, between 1.0 and 2.0
        XCTAssertEqual(stats.p95Duration, 1.85, accuracy: 1e-9)
    }

    func testEmptyStatistics() {
        XCTAssertEqual(StallRecorder().statistics, .empty)
    }

    func testCapacityEvictsOldest() {
        let recorder = StallRecorder(capacity: 3)
        [0.3, 0.4, 0.5, 0.6].forEach { recorder.record(event(duration: $0)) }
        XCTAssertEqual(recorder.allEvents.map(\.duration), [0.4, 0.5, 0.6])
    }
}

final class BreadcrumbTrailTests: XCTestCase {
    func testLatestBefore() {
        let clock = FakeClock()
        let trail = BreadcrumbTrail(clock: clock)
        trail.mark("first")
        clock.advance(by: 1)
        trail.mark("second")
        clock.advance(by: 1)
        trail.mark("third")

        XCTAssertEqual(trail.latest(before: 0), "first")
        XCTAssertEqual(trail.latest(before: 1.5), "second")
        XCTAssertEqual(trail.latest(before: 100), "third")
        XCTAssertNil(BreadcrumbTrail(clock: clock).latest(before: 100))
    }

    func testCapacityEvictsOldest() {
        let clock = FakeClock()
        let trail = BreadcrumbTrail(capacity: 2, clock: clock)
        trail.mark("a")
        trail.mark("b")
        trail.mark("c")
        XCTAssertEqual(trail.snapshot.map(\.label), ["b", "c"])
    }
}
