import Foundation
import os

/// Sends a probe to the main thread and calls back when it is answered.
/// The production implementation dispatches to the main queue; tests use
/// a fake they can answer by hand.
public protocol MainThreadPinger {
    func ping(completion: @escaping () -> Void)
}

public struct DispatchMainPinger: MainThreadPinger {
    public init() {}
    public func ping(completion: @escaping () -> Void) {
        DispatchQueue.main.async(execute: completion)
    }
}

public struct StallDetectorConfiguration: Equatable, Sendable {
    /// How long the main thread may take to answer before it counts as a
    /// stall. 250 ms is well past a dropped frame and well before users
    /// reach for the force-quit gesture.
    public var threshold: TimeInterval
    /// How often the watchdog checks on an outstanding ping. Only affects
    /// early-warning latency; the measured duration is exact regardless.
    public var checkInterval: TimeInterval

    public init(threshold: TimeInterval = 0.25, checkInterval: TimeInterval = 0.05) {
        self.threshold = threshold
        self.checkInterval = checkInterval
    }
}

/// Watches the main thread for stalls from a background queue.
///
/// The detector keeps one ping outstanding at a time. A background timer
/// checks whether the ping has been answered; crossing the threshold
/// fires `onEarlyWarning` once, and when the answer finally arrives the
/// full stall duration is recorded and `onStall` fires. Because the ping
/// is an ordinary main-queue block, this needs no private APIs and is
/// safe to ship.
///
/// Threading: `onEarlyWarning` runs on the watchdog queue. `onStall` runs
/// on whatever thread answers the ping, which for `DispatchMainPinger`
/// is the main thread, right after it unblocks.
public final class StallDetector {
    public var onStall: ((StallEvent) -> Void)?
    public var onEarlyWarning: ((TimeInterval) -> Void)?

    public let recorder: StallRecorder
    public let breadcrumbs: BreadcrumbTrail

    private let configuration: StallDetectorConfiguration
    private let clock: StallClock
    private let pinger: MainThreadPinger
    private let signposter = OSSignposter(subsystem: "HangWatch", category: "Stall")
    private let queue = DispatchQueue(label: "hangwatch.watchdog")
    private let lock = NSLock()

    private var pingSentAt: TimeInterval?
    private var earlyWarningFired = false
    private var timer: DispatchSourceTimer?

    public init(
        configuration: StallDetectorConfiguration = StallDetectorConfiguration(),
        clock: StallClock = SystemClock(),
        pinger: MainThreadPinger = DispatchMainPinger(),
        recorder: StallRecorder = StallRecorder(),
        breadcrumbs: BreadcrumbTrail? = nil
    ) {
        self.configuration = configuration
        self.clock = clock
        self.pinger = pinger
        self.recorder = recorder
        self.breadcrumbs = breadcrumbs ?? BreadcrumbTrail(clock: clock)
    }

    /// Starts the background watchdog timer. Safe to call when running.
    public func start() {
        lock.lock()
        defer { lock.unlock() }
        guard timer == nil else { return }
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(
            deadline: .now(),
            repeating: configuration.checkInterval,
            leeway: .milliseconds(5))
        source.setEventHandler { [weak self] in self?.tick() }
        source.resume()
        timer = source
    }

    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        timer?.cancel()
        timer = nil
        pingSentAt = nil
    }

    /// One watchdog check. Internal so tests can drive the state machine
    /// deterministically with a fake clock and pinger.
    func tick() {
        lock.lock()
        if let sentAt = pingSentAt {
            let elapsed = clock.now() - sentAt
            if elapsed > configuration.threshold && !earlyWarningFired {
                earlyWarningFired = true
                lock.unlock()
                signposter.emitEvent("Stall early warning")
                onEarlyWarning?(elapsed)
                return
            }
            lock.unlock()
            return
        }
        let sentAt = clock.now()
        pingSentAt = sentAt
        earlyWarningFired = false
        lock.unlock()
        pinger.ping { [weak self] in
            self?.handlePong(sentAt: sentAt)
        }
    }

    private func handlePong(sentAt: TimeInterval) {
        let duration = clock.now() - sentAt
        lock.lock()
        if pingSentAt == sentAt {
            pingSentAt = nil
        }
        lock.unlock()
        guard duration > configuration.threshold else { return }
        let event = StallEvent(
            startedAt: sentAt,
            duration: duration,
            threshold: configuration.threshold,
            breadcrumb: breadcrumbs.latest(before: sentAt))
        recorder.record(event)
        signposter.emitEvent("Stall detected")
        onStall?(event)
    }
}
