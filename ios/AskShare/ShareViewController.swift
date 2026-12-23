import UIKit
import SwiftUI
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let model = ShareModel()
        let content = SharePanel(input:model) { [weak self] in
            model.chat.stop()
            self?.extensionContext?.completeRequest(returningItems: nil)
        }
        let host = UIHostingController(rootView:content)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        let attachments = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        model.load(attachments)
    }
}

@MainActor
final class ShareModel: ObservableObject {
    let chat = Conversation()
    @Published var source = ""
    @Published var photo: Data?
    @Published var error = ""
    @Published var pending = true
    @Published var message = ""
    @Published var attached = true
    func load(_ items: [NSItemProvider]) {
        guard Vault.sharedURL != nil else {
            error = "分享扩展与主应用需要签入相同的 App Group。请检查签名。"
            pending = false
            return
        }
        guard Vault.settings.shareEnabled && Vault.settings.isEnabled("share") else {
            error = "分享问答模式未启用，请在 XRR 设置里开启。"
            pending = false
            return
        }
        let types = [UTType.image, .plainText, .url]
        for type in types {
            guard let provider = items.first(where: { $0.hasItemConformingToTypeIdentifier(type.identifier) }) else { continue }
            provider.loadDataRepresentation(forTypeIdentifier:type.identifier) { data, _ in
                Task { @MainActor in
                    defer { self.pending = false }
                    guard let data else { self.error = "无法加载所分享的项目。"; return }
                    if type == .image {
                        do { self.photo = try Conversation.jpeg(data) }
                        catch { self.error = error.localizedDescription }
                    } else if type == .url {
                        self.source = URL(dataRepresentation:data,relativeTo:nil)?.absoluteString ?? ""
                    } else { self.source = String(decoding: data.prefix(40000), as: UTF8.self) }
                    if self.source.isEmpty && self.photo == nil && self.error.isEmpty { self.error = "未读到分享内容。" }
                }
            }
            return
        }
        pending = false
    }

    func send() {
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let q = text + ((attached && !source.isEmpty) ? "\n\n分享的材料：\n" + String(source.prefix(11500)) : "")
        do {
            try chat.start(q, image: attached ? photo : nil)
            message = ""
            attached = false
            error = ""
        } catch { self.error = error.localizedDescription }
    }
}

struct SharePanel: View {
    @ObservedObject var input: ShareModel
    let close: () -> Void
    var body: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:14) {
                if input.pending { ProgressView("读取分享内容…") }
                if !input.error.isEmpty { Text(input.error).foregroundStyle(.orange) }
                if !input.source.isEmpty || input.photo != nil {
                    HStack {
                        if let data = input.photo, let photo = UIImage(data:data) {
                            Image(uiImage:photo).resizable().scaledToFit().frame(width:52,height:56)
                        }
                        Toggle(input.source.isEmpty ? "附上这张图片" : String(input.source.prefix(75)), isOn:$input.attached).lineLimit(2)
                    }.padding(12).background(.thinMaterial,in:RoundedRectangle(cornerRadius:15))
                }
                if Vault.settings.demo { Text("离线演示 · 不会发送网络请求").foregroundStyle(.secondary).font(.footnote) }
                else { Text("发送给 " + (URL(string:Vault.settings.baseURL)?.host ?? "已设置的模型服务")).font(.footnote).foregroundStyle(.secondary) }
                ShareAnswer(chat:input.chat)
                TextField("输入问题，或直接追问",text:$input.message,axis:.vertical).lineLimit(1...5)
                    .padding(14).background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
                HStack {
                    Button("新对话") { input.chat.reset(); input.message = ""; input.attached = true }
                    Spacer()
                    Button("发送", systemImage:"arrow.up") { input.send() }
                        .buttonStyle(.borderedProminent)
                        .disabled(input.pending || !input.error.isEmpty && input.chat.turn == nil && input.source.isEmpty && input.photo == nil || input.message.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || !Vault.settings.shareEnabled || Vault.sharedURL == nil)
                }
            }.padding().navigationTitle("询问 XRR").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成",action:close) } }
        }.tint(Color(red:0.06,green:0.55,blue:0.47))
    }
}

struct ShareAnswer: View {
    @ObservedObject var chat: Conversation
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                if let turn = chat.turn {
                    Text(turn.question.components(separatedBy:"\n\n分享的材料：")[0]).font(.headline)
                    Text(!turn.error.isEmpty ? turn.error : (chat.showing.isEmpty ? "等待回答…" : chat.showing)).textSelection(.enabled)
                } else {
                    Text("输入你想了解的问题。所选内容只在点击发送后附上。").foregroundStyle(.secondary)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
        HStack {
            if chat.busy || chat.frozen != nil {
                Button(chat.frozen == nil ? "暂停阅读" : "继续阅读") { chat.pause(chat.frozen == nil) }
            }
            if chat.busy {
                Spacer()
                Button("停止生成",role:.destructive) { chat.stop() }
            }
        }
    }
}
