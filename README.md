# HangWatch

A main-thread stall detector for iOS. It watches the main run loop from a
background queue, records every freeze longer than a threshold, and tells
you what the app was doing right before it froze.

## How it works

The detector keeps one ping outstanding on the main queue at a time. A
background watchdog checks whether the ping has been answered:

- Crossing the threshold (250 ms by default) fires an early warning while
  the stall is still happening, so you can log or snapshot state live.
- When the main thread finally answers, the full stall duration is
  recorded with a severity band and the most recent breadcrumb.
- Stalls are emitted as signposts, so they show up in Instruments next to
  the work that caused them.

Because the ping is an ordinary main-queue block, this needs no private
APIs and is safe to ship in production builds.

## Breadcrumbs instead of fake stacks

HangWatch deliberately does not capture the main thread's stack. Doing
that reliably needs private APIs or a crash-reporter-grade unwinder, and
a wrong stack sends you debugging the wrong code. Breadcrumbs are the
honest alternative: mark checkpoints at flow boundaries and every stall
report names the last one before the freeze.

```swift
let detector = StallDetector()
detector.onStall = { event in
    print("stall \(event.duration)s after \(event.breadcrumb ?? "unknown")")
}
detector.start()

// At flow boundaries:
detector.breadcrumbs.mark("checkout tapped")
detector.breadcrumbs.mark("payment sheet presented")
```

## Frame pacing

`DisplayLinkMonitor` (iOS) collects CADisplayLink timestamps and reduces
them to average FPS, worst frame, and dropped-frame count through
`FrameStats`. The math is platform independent and unit tested; the
monitor is the thin shell around it.

## Debug HUD

`HangHUDView` is a small SwiftUI overlay showing stall count, longest and
p95 durations, and the five most recent stalls with severity colors. It
is value-driven: pass `recorder.allEvents` and `recorder.statistics`
from wherever your app already refreshes debug UI.

## Design notes

- The clock and the pinger are protocols. Tests drive the detector with a
  fake clock and a hand-answered pinger, so stall durations in tests are
  exact, not slept-and-hoped.
- One outstanding ping at a time. Queueing pings behind a stall would
  measure the queue, not the stall.
- Severity bands are multiples of the threshold (noticeable, hang,
  severe), so they stay meaningful when the threshold is tuned.
- Recorder and breadcrumb trail are bounded ring buffers. A detector
  that grows memory forever becomes the bug it was hunting.

## Requirements

iOS 16+ or macOS 13+, Swift 5.9+. No third-party dependencies.

## Tests

```sh
swift test
```

Or open `HangWatch.xcodeproj` in Xcode; the project and the Swift package share the same Sources and Tests folders.

Detector state machine (fast pong, exact stall duration, early warning
once per stall, breadcrumb attachment, recovery), recorder statistics,
breadcrumb lookup, and frame math are covered.

## License

MIT. See [LICENSE](LICENSE).
