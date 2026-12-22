import WidgetKit
import SwiftUI
import ActivityKit
import AppIntents

struct Controls: View {
    let context: ActivityViewContext<AnswerStatus>
    var body: some View {
        HStack {
            if context.state.phase == "streaming" {
                Button(intent: ReadingIntent(context.attributes.request)) {
                    Label(context.state.paused ? "继续阅读" : "暂停阅读",
                          systemImage: context.state.paused ? "play.fill" : "pause.fill")
                }.tint(.mint)
                Button(intent: InterruptIntent(context.attributes.request)) {
                    Label("停止生成", systemImage: "stop.fill")
                }.tint(.orange)
            }
        }.buttonStyle(.bordered).font(.subheadline)
    }
}

@main
struct XRRStatusWidget: Widget {
    func phase(_ state: AnswerStatus.ContentState) -> String {
        if state.paused { return "阅读暂停" }
        switch state.phase {
        case "done": return "已完成"
        case "stopped": return "已停止"
        case "failed": return "生成失败"
        default: return "正在生成"
        }
    }
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AnswerStatus.self) { context in
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Label("XRR", systemImage:"waveform").bold().foregroundStyle(.mint)
                    Text(phase(context.state))
                    Spacer()
                    Text("\(context.state.count) 字").monospacedDigit()
                }
                if !context.state.preview.isEmpty {
                    Text(context.state.preview).font(.callout).lineLimit(2).privacySensitive()
                }
                Controls(context:context)
            }.padding().activityBackgroundTint(.black.opacity(0.9)).foregroundStyle(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Label("XRR", systemImage:"waveform").foregroundStyle(.mint) }
                DynamicIslandExpandedRegion(.trailing) { Text("\(context.state.count) 字").monospacedDigit() }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment:.leading) {
                        Text(context.state.preview.isEmpty ? phase(context.state) : context.state.preview)
                            .font(.callout).lineLimit(2).privacySensitive()
                        Controls(context:context)
                    }
                }
            } compactLeading: {
                Image(systemName:"waveform").foregroundStyle(.mint)
            } compactTrailing: {
                Text("\(context.state.count)").font(.caption2).monospacedDigit()
            } minimal: {
                Image(systemName:"waveform").foregroundStyle(.mint)
            }.keylineTint(.mint)
        }
    }
}
