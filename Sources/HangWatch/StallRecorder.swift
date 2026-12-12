import Foundation

/// Thread-safe ring buffer of stall events with summary statistics.
public final class StallRecorder {
    public struct Statistics: Equatable, Sendable {
        public let count: Int
        public let totalDuration: TimeInterval
        public let longestDuration: TimeInterval
        public let meanDuration: TimeInterval
        public let p95Duration: TimeInterval

        public static let empty = Statistics(
            count: 0, totalDuration: 0, longestDuration: 0,
            meanDuration: 0, p95Duration: 0)
    }

    private var events: [StallEvent] = []
    private let capacity: Int
    private let lock = NSLock()

    public init(capacity: Int = 200) {
        self.capacity = max(capacity, 1)
    }

    public func record(_ event: StallEvent) {
        lock.lock()
        defer { lock.unlock() }
        events.append(event)
        if events.count > capacity {
            events.removeFirst(events.count - capacity)
        }
    }

    public var allEvents: [StallEvent] {
        lock.lock()
        defer { lock.unlock() }
        return events
    }

    public var statistics: Statistics {
        let snapshot = allEvents
        guard !snapshot.isEmpty else { return .empty }
        let durations = snapshot.map(\.duration).sorted()
        let total = durations.reduce(0, +)
        return Statistics(
            count: snapshot.count,
            totalDuration: total,
            longestDuration: durations.last ?? 0,
            meanDuration: total / Double(snapshot.count),
            p95Duration: Self.percentile(durations, 0.95))
    }

    /// Linear interpolation between closest ranks.
    private static func percentile(_ sorted: [Double], _ q: Double) -> Double {
        if sorted.count == 1 { return sorted[0] }
        let rank = q * Double(sorted.count - 1)
        let lower = Int(rank.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        let fraction = rank - Double(lower)
        return sorted[lower] + fraction * (sorted[upper] - sorted[lower])
    }
}
