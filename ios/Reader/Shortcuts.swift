import AppIntents
import SwiftUI
import UniformTypeIdentifiers
import ActivityKit

struct AskXRR: LiveActivityIntent {
    static var title: LocalizedStringResource = "询问 XRR"
    static var description = IntentDescription("输入问题，可选传入截图。每次均为独立问题，并停止未完成的请求。")
    static var openAppWhenRun = false
    @Parameter(title: "问题", requestValueDialog: "想问什么？") var question: String
    @Parameter(title: "附带图片", supportedContentTypes: [.image]) var picture: IntentFile?

    @MainActor private func submit(progress: Progress? = nil) async throws -> Exchange {
        guard Vault.settings.isEnabled("card") else {
            throw Problem("快捷卡片模式未启用，请先在 XRR 设置中开启。")
        }
        #if canImport(Flutter)
        NativeHost.install()
        #endif
        let chat = Conversation.main
        let input = try picture.map { try Conversation.jpeg($0.data) }
        let id = try chat.start(question, image: input, fresh: true)
        let item = try await chat.wait(for: id) { size in
            // Report received bytes, not simulated elapsed-time progress.
            if let progress, Int64(size) > progress.completedUnitCount {
                progress.totalUnitCount = 300_000
                progress.completedUnitCount = Int64(size)
                progress.localizedAdditionalDescription = "已接收 \(size) 字节"
            }
        }
        progress?.totalUnitCount = Int64(max(1,item.answer.utf8.count))
        progress?.completedUnitCount = Int64(max(1,item.answer.utf8.count))
        return item
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ShowsSnippetIntent {
        let item: Exchange
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) {
            item = try await performBackgroundTask {
                try await submit(progress: progress)
            }
        } else {
            item = try await submit()
        }
        #else
        item = try await submit()
        #endif
        let value = item.answer.isEmpty ? "已停止生成。" : item.answer
        return .result(value: value, snippetIntent: AnswerCard(item.id, value))
    }
}

#if compiler(>=6.4)
@available(iOS 27.0, *)
extension AskXRR: LongRunningIntent {}
#endif

struct ChangePage: AppIntent {
    static var title: LocalizedStringResource = "翻阅 XRR 回答"
    static var isDiscoverable = false
    @Parameter(title: "回答") var answerID: String
    @Parameter(title: "页数") var position: Int
    init() {}
    init(_ id: String, _ number: Int) { answerID = id; position = number }
    func perform() async throws -> some IntentResult {
        Vault.defaults.set(answerID, forKey: "pageAnswer")
        Vault.defaults.set(max(position,0), forKey: "pageNumber")
        return .result()
    }
}

struct AnswerCard: SnippetIntent {
    static var title: LocalizedStringResource = "XRR 回答"
    @Parameter(title:"编号") var answerID: String
    @Parameter(title:"回答") var content: String
    init() {}
    init(_ id: String, _ text: String) {
        answerID = id
        content = text
    }
    @MainActor func perform() async throws -> some IntentResult & ShowsSnippetView {
        let pageSize = 120
        let pages = max(1,(content.count + pageSize - 1) / pageSize)
        let currentPage = Vault.defaults.string(forKey: "pageAnswer") == answerID
            ? min(pages - 1, max(0,Vault.defaults.integer(forKey: "pageNumber"))) : 0
        let displayed = String(content.dropFirst(currentPage * pageSize).prefix(pageSize))
        return .result(view: VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("XRR", systemImage: "waveform").bold()
                Spacer()
                Text("\(currentPage + 1) / \(pages)").monospacedDigit().foregroundStyle(.secondary)
            }
            Text(displayed).font(.callout).fixedSize(horizontal:false,vertical:true)
            if pages > 1 {
                HStack {
                    if currentPage > 0 {
                        Button("上一页", intent: ChangePage(answerID, currentPage - 1))
                    }
                    Spacer()
                    if currentPage + 1 < pages {
                        Button("下一页", intent: ChangePage(answerID, currentPage + 1))
                    }
                }.buttonStyle(.bordered)
            }
        }.padding())
    }
}

struct XRRShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AskXRR(), phrases: ["询问 \(.applicationName)", "Ask \(.applicationName)"], shortTitle: "询问 XRR", systemImageName:"text.bubble")
        AppShortcut(intent: InterruptIntent(), phrases: ["停止 \(.applicationName) 生成", "Stop \(.applicationName)"], shortTitle: "停止生成",systemImageName:"stop.circle")
        AppShortcut(intent: ReadingIntent(), phrases: ["切换 \(.applicationName) 阅读暂停","Pause \(.applicationName) reading"], shortTitle:"暂停或继续阅读",systemImageName:"pause.circle")
    }
}
