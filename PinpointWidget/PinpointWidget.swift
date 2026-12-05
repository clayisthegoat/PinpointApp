import WidgetKit
import ActivityKit
import SwiftUI

struct PinpointEntry: TimelineEntry {
    let date: Date
    var status: PinpointWidgetStatus?
    var stale: Bool {
        guard status?.active == true else { return false }
        return status?.staleAfter.map { $0 <= date } ?? true
    }
}

struct PinpointProvider: TimelineProvider {
    func placeholder(in context: Context) -> PinpointEntry { PinpointEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (PinpointEntry) -> Void) {
        completion(PinpointEntry(date: .now, status: PinpointWidgetStatus.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PinpointEntry>) -> Void) {
        let now = Date.now
        let status = PinpointWidgetStatus.read()
        var entries = [PinpointEntry(date: now, status: status)]
        if status?.active == true, let expiry = status?.staleAfter, expiry > now {
            entries.append(PinpointEntry(date: expiry, status: status))
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(300))))
    }
}

struct PinpointWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PinpointWidgetStatus.kind, provider: PinpointProvider()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                Label("Pinpoint", systemImage: "mappin.circle.fill").font(.headline)
                Text(entry.stale ? "Open to verify session" : entry.status?.status ?? "Open to check session")
                    .font(.caption).foregroundStyle(.secondary)
                if let status = entry.status, status.active {
                    Text(status.mode).font(.caption)
                    if status.mode != "Stationary" { ProgressView(value: status.progress) }
                    if let confirmedAt = status.confirmedAt {
                        Text(confirmedAt, style: .relative).font(.caption2)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .containerBackground(for: .widget) { Color.blue.opacity(0.08) }
        }.configurationDisplayName("Pinpoint status")
            .description("Shows the last reported location session status.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct PinpointDiagnosticActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PinpointActivityAttributes.self) { context in
            HStack {
                Image(systemName: "mappin.circle.fill").foregroundStyle(.blue)
                VStack(alignment: .leading) {
                    Text("Pinpoint").font(.headline)
                    Text(context.state.status).font(.caption)
                }
                Spacer()
                Text(context.attributes.started, style: .timer).monospacedDigit()
            }.padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "mappin.circle.fill").foregroundStyle(.blue) }
                DynamicIslandExpandedRegion(.trailing) { Text(context.attributes.started, style: .timer).monospacedDigit() }
                DynamicIslandExpandedRegion(.bottom) { Text(context.state.status) }
            } compactLeading: {
                Image(systemName: "mappin.circle.fill").foregroundStyle(.blue)
            } compactTrailing: {
                Text(context.attributes.started, style: .timer).monospacedDigit().frame(width: 48)
            } minimal: {
                Image(systemName: "mappin.circle.fill")
            }
        }
    }
}

@main
struct PinpointWidgetBundle: WidgetBundle {
    var body: some Widget {
        PinpointWidget()
        PinpointDiagnosticActivity()
        PinpointSimulationActivity()
    }
}

struct PinpointSimulationActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PinpointSimulationAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Pinpoint", systemImage: "location.fill").font(.headline)
                    Spacer()
                    Text(context.attributes.started, style: .timer).monospacedDigit()
                }
                Text(context.isStale ? "Status needs verification" : context.state.status)
                Text(context.state.mode).font(.caption)
                if context.state.mode != "Stationary" { ProgressView(value: context.state.progress) }
            }.padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "location.fill") }
                DynamicIslandExpandedRegion(.trailing) { Text(context.attributes.started, style: .timer) }
                DynamicIslandExpandedRegion(.bottom) { Text(context.isStale ? "Check Pinpoint" : context.state.status + " · " + context.state.mode) }
            } compactLeading: {
                Image(systemName: "location.fill")
            } compactTrailing: {
                Text(context.isStale ? "?" : "GPS")
            } minimal: {
                Image(systemName: "location.fill")
            }
        }
    }
}
