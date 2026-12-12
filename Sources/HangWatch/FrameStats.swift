import Foundation

/// Frame pacing summary computed from display-link timestamps.
///
/// The math is platform independent and unit tested; `DisplayLinkMonitor`
/// below is the thin iOS shell that feeds it real timestamps.
public struct FrameStats: Equatable, Sendable {
    public let frameCount: Int
    public let averageFPS: Double
    public let worstFrameDuration: TimeInterval
    /// Frames that took more than 1.5x the expected duration, which is
    /// where a missed vsync becomes visible as judder.
    public let droppedFrameCount: Int

    public init(
        timestamps: [TimeInterval],
        expectedFrameDuration: TimeInterval = 1.0 / 60.0
    ) {
        frameCount = timestamps.count
        guard timestamps.count > 1 else {
            averageFPS = 0
            worstFrameDuration = 0
            droppedFrameCount = 0
            return
        }
        var worst: TimeInterval = 0
        var dropped = 0
        for index in 1..<timestamps.count {
            let interval = timestamps[index] - timestamps[index - 1]
            worst = max(worst, interval)
            if interval > expectedFrameDuration * 1.5 {
                dropped += 1
            }
        }
        let total = timestamps.last! - timestamps.first!
        averageFPS = total > 0 ? Double(timestamps.count - 1) / total : 0
        worstFrameDuration = worst
        droppedFrameCount = dropped
    }
}

#if os(iOS)
import UIKit

/// Feeds CADisplayLink timestamps into `FrameStats`.
///
/// Call `stop()` when done: the display link retains its target, so the
/// monitor lives until invalidated. That is the standard CADisplayLink
/// contract, stated here so nobody has to rediscover it.
public final class DisplayLinkMonitor {
    private var displayLink: CADisplayLink?
    private var timestamps: [TimeInterval] = []
    private let capacity: Int

    /// Expected frame duration for dropped-frame detection. Set this from
    /// the display's maximum refresh rate on ProMotion devices.
    public var expectedFrameDuration: TimeInterval = 1.0 / 60.0

    public init(capacity: Int = 600) {
        self.capacity = max(capacity, 2)
    }

    public func start() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    public func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    public var currentStats: FrameStats {
        FrameStats(timestamps: timestamps, expectedFrameDuration: expectedFrameDuration)
    }

    @objc private func step() {
        guard let link = displayLink else { return }
        timestamps.append(link.timestamp)
        if timestamps.count > capacity {
            timestamps.removeFirst(timestamps.count - capacity)
        }
    }
}
#endif
