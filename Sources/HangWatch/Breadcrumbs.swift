import Foundation

/// One checkpoint the app marked on its way through a flow.
public struct Breadcrumb: Equatable, Sendable {
    public let time: TimeInterval
    public let label: String

    public init(time: TimeInterval, label: String) {
        self.time = time
        self.label = label
    }
}

/// A thread-safe ring buffer of checkpoints.
///
/// HangWatch deliberately does not capture the main thread's stack: doing
/// that reliably needs private APIs or a crash-reporter-grade unwinder,
/// and a wrong stack is worse than none. Breadcrumbs are the honest
/// alternative. Mark them at flow boundaries ("checkout tapped", "payment
/// sheet presented", "image decode started") and every stall report names
/// the last checkpoint before the freeze.
public final class BreadcrumbTrail {
    private var entries: [Breadcrumb] = []
    private let capacity: Int
    private let clock: StallClock
    private let lock = NSLock()

    public init(capacity: Int = 50, clock: StallClock = SystemClock()) {
        self.capacity = max(capacity, 1)
        self.clock = clock
    }

    public func mark(_ label: String) {
        lock.lock()
        defer { lock.unlock() }
        entries.append(Breadcrumb(time: clock.now(), label: label))
        if entries.count > capacity {
            entries.removeFirst(entries.count - capacity)
        }
    }

    /// The most recent breadcrumb at or before the given time.
    public func latest(before time: TimeInterval) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return entries.last { $0.time <= time }?.label
    }

    public var snapshot: [Breadcrumb] {
        lock.lock()
        defer { lock.unlock() }
        return entries
    }
}
