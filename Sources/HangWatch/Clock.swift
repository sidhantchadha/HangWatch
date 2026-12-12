import Foundation

/// A monotonic time source, in seconds. Injected everywhere so detector
/// behavior can be tested deterministically with a fake clock instead of
/// sleeping and hoping.
public protocol StallClock {
    func now() -> TimeInterval
}

/// Production clock backed by system uptime, which never jumps backwards
/// when the wall clock is adjusted.
public struct SystemClock: StallClock {
    public init() {}
    public func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}
