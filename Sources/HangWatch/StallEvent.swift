import Foundation

/// One detected main-thread stall: the main run loop failed to answer a
/// watchdog ping within the configured threshold.
public struct StallEvent: Equatable, Sendable {
    /// Severity bands, expressed as multiples of the detector threshold so
    /// they stay meaningful when the threshold is tuned.
    public enum Severity: String, Equatable, Sendable {
        /// Between 1x and 2x the threshold. Users feel a hitch.
        case noticeable
        /// Between 2x and 8x the threshold. Users call this a hang.
        case hang
        /// Beyond 8x the threshold. Something is badly wrong.
        case severe
    }

    /// Clock time at which the unanswered ping was sent. The stall began
    /// at or shortly after this moment.
    public let startedAt: TimeInterval
    /// How long the main thread took to answer, in seconds.
    public let duration: TimeInterval
    /// The threshold this event exceeded, in seconds.
    public let threshold: TimeInterval
    /// The most recent breadcrumb marked before the stall, if any. This is
    /// usually the fastest route to the code that blocked.
    public let breadcrumb: String?

    public var severity: Severity {
        switch duration / threshold {
        case ..<2: return .noticeable
        case ..<8: return .hang
        default: return .severe
        }
    }

    public init(
        startedAt: TimeInterval,
        duration: TimeInterval,
        threshold: TimeInterval,
        breadcrumb: String?
    ) {
        self.startedAt = startedAt
        self.duration = duration
        self.threshold = threshold
        self.breadcrumb = breadcrumb
    }
}
