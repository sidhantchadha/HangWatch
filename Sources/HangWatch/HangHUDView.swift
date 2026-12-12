#if canImport(SwiftUI)
import SwiftUI

/// A small debug overlay summarizing recent stalls. Value-driven on
/// purpose: feed it `recorder.allEvents` and `recorder.statistics` from
/// wherever your app already refreshes debug UI, and it renders. No
/// observation plumbing to fight with.
public struct HangHUDView: View {
    private let events: [StallEvent]
    private let statistics: StallRecorder.Statistics

    public init(events: [StallEvent], statistics: StallRecorder.Statistics) {
        self.events = events
        self.statistics = statistics
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("HangWatch")
                .font(.headline)
            Text("\(statistics.count) stalls, longest \(milliseconds(statistics.longestDuration)), "
                + "p95 \(milliseconds(statistics.p95Duration))")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(Array(events.suffix(5).reversed().enumerated()), id: \.offset) { _, event in
                HStack(spacing: 6) {
                    Circle()
                        .fill(color(for: event.severity))
                        .frame(width: 8, height: 8)
                    Text(milliseconds(event.duration))
                        .font(.caption.monospacedDigit())
                    if let breadcrumb = event.breadcrumb {
                        Text(breadcrumb)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func milliseconds(_ seconds: TimeInterval) -> String {
        String(format: "%.0f ms", seconds * 1000)
    }

    private func color(for severity: StallEvent.Severity) -> Color {
        switch severity {
        case .noticeable: return .yellow
        case .hang: return .orange
        case .severe: return .red
        }
    }
}
#endif
