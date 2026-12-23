import ActivityKit
import AppIntents
import Foundation

struct AnswerStatus: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var count: Int
        var phase: String
        var preview: String
        var paused: Bool
    }
    var request: String
}

/// LiveActivityIntent executes in the host application process.
struct InterruptIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "停止 XRR 生成"
    static var openAppWhenRun = false
    @Parameter(title: "请求编号", default: "") var request: String
    init() {}
    init(_ id: String) { request = id }

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        if request.isEmpty || Conversation.main.turn?.id == request {
            Conversation.main.stop()
        }
        #endif
        if request.isEmpty || Vault.owner == request { Vault.owner = "" }
        return .result()
    }
}

struct ReadingIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "切换 XRR 阅读暂停"
    static var openAppWhenRun = false
    @Parameter(title: "请求编号", default: "") var request: String
    init() {}
    init(_ id: String) { request = id }
    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        let chat = Conversation.main
        if request.isEmpty || chat.turn?.id == request {
            chat.pause(chat.frozen == nil)
            Reader.shared.refresh()
        }
        #endif
        return .result()
    }
}

#if !WIDGET_EXTENSION
@MainActor
final class ProgressPanel {
    static let shared = ProgressPanel()
    private var current: Activity<AnswerStatus>?
    private var lastUpdate = Date.distantPast
    private var lastPaused = false
    private(set) var issue = ""

    func sync(_ chat: Conversation) {
        guard let value = chat.turn else { dismiss(); return }
        if current?.attributes.request != value.id { dismiss() }
        guard Vault.settings.isEnabled("island") else { dismiss(); return }
        let state = AnswerStatus.ContentState(count: chat.showing.count, phase: value.status,
            preview: Vault.settings.showPreview ? String(chat.showing.suffix(55)) : "",
            paused: chat.frozen != nil)
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(150))
        if chat.busy {
            if let active = current {
                guard Date().timeIntervalSince(lastUpdate) >= 2 || lastPaused != state.paused else { return }
                Task { await active.update(content) }
            } else {
                guard ActivityAuthorizationInfo().areActivitiesEnabled else {
                    issue = "系统未开启实时活动，回答仍可在应用里查看。"
                    return
                }
                do {
                    current = try Activity.request(attributes: AnswerStatus(request: value.id), content: content, pushType: nil)
                    issue = ""
                } catch { issue = "系统未允许显示实时活动，回答仍可在应用里查看。" }
            }
            lastPaused = state.paused
            lastUpdate = Date()
        } else if let active = current {
            current = nil
            Task { await active.end(content, dismissalPolicy: .after(Date().addingTimeInterval(25))) }
        }
    }
    func dismiss() {
        if let old = current { Task { await old.end(nil, dismissalPolicy: .immediate) } }
        current = nil
        issue = ""
    }
}
#endif
