import XCTest
@testable import HangWatch

final class FrameStatsTests: XCTestCase {
    func testPerfect60FPS() {
        let timestamps = (0..<121).map { Double($0) / 60.0 }
        let stats = FrameStats(timestamps: timestamps)
        XCTAssertEqual(stats.frameCount, 121)
        XCTAssertEqual(stats.averageFPS, 60, accuracy: 0.01)
        XCTAssertEqual(stats.droppedFrameCount, 0)
        XCTAssertEqual(stats.worstFrameDuration, 1.0 / 60.0, accuracy: 1e-9)
    }

    func testDroppedFramesAndWorst() {
        // 60 fps, then a 100 ms hitch, then 60 fps again.
        var timestamps = (0..<60).map { Double($0) / 60.0 }
        let hitchStart = timestamps.last!
        timestamps.append(hitchStart + 0.1)
        timestamps.append(hitchStart + 0.1 + 1.0 / 60.0)
        let stats = FrameStats(timestamps: timestamps)
        XCTAssertEqual(stats.droppedFrameCount, 1)
        XCTAssertEqual(stats.worstFrameDuration, 0.1, accuracy: 1e-9)
        XCTAssertLessThan(stats.averageFPS, 60)
    }

    func testTooFewTimestamps() {
        XCTAssertEqual(FrameStats(timestamps: []).averageFPS, 0)
        XCTAssertEqual(FrameStats(timestamps: [1.0]).droppedFrameCount, 0)
    }
}
