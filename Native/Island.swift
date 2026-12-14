import SwiftUI
import WidgetKit
import ActivityKit

@available(iOSApplicationExtension 16.2, *)
struct Countdown: View {
    let value: RouteState.ContentState
    var body: some View {
        Group {
            if value.hold {
                Text(String(format: "%02d:%02d", value.remaining / 60, value.remaining % 60))
            } else {
                Text(timerInterval: value.start...max(value.end, value.start), countsDown: true)
            }
        }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
    }
}

@available(iOSApplicationExtension 16.2, *)
struct Journey: View {
    var state: RouteState.ContentState
    var body: some View {
        if state.hold {
            ProgressView(value: state.progress)
        } else {
            ProgressView(timerInterval: state.start...max(state.end, state.start), countsDown: false)
                .labelsHidden()
        }
    }
}

@main
@available(iOSApplicationExtension 16.2, *)
struct AirWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RouteState.self) { c in
            VStack(spacing: 8) {
                HStack {
                    Label(c.attributes.number, systemImage: "airplane")
                    Spacer()
                    Text(c.state.hold ? "航程暂停" : c.isStale ? "已抵达" : "专注飞行")
                    if !c.state.seat.isEmpty { Text("·  " + c.state.seat) }
                }.font(.caption.bold()).foregroundStyle(.secondary)
                HStack {
                    Text(c.attributes.origin)
                    Image(systemName:"arrow.right").font(.headline)
                    Text(c.attributes.destination)
                    Spacer()
                    Countdown(value:c.state).frame(width:105).multilineTextAlignment(.trailing)
                }.font(.title2.bold())
                Journey(state:c.state)
            }.padding().tint(.cyan)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(c.attributes.origin,systemImage:"airplane.departure").bold()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Label(c.attributes.destination,systemImage:"airplane.arrival").bold()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(c.attributes.number)
                        Journey(state:c.state)
                        Countdown(value:c.state).frame(width:76)
                    }.font(.subheadline).tint(.cyan)
                }
            } compactLeading: {
                Image(systemName:c.state.hold ? "pause.fill" : "airplane").foregroundStyle(.cyan)
            } compactTrailing: {
                Countdown(value:c.state).font(.caption).frame(width:52)
            } minimal: {
                Image(systemName:c.state.hold ? "pause.fill" : "airplane")
            }
        }
    }
}
