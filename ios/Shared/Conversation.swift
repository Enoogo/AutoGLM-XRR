import Foundation
import Combine
import UIKit

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum ResponseReader {
    static func content(_ data: Data) throws -> String? {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if json["error"] != nil { throw Problem("服务端报告了错误，请核对模型和额度。") }
        guard let choice = (json["choices"] as? [[String: Any]])?.first else { return nil }
        let field = (choice["delta"] ?? choice["message"]) as? [String: Any]
        return field?["content"] as? String
    }

    static func request(settings: Settings, question: String, image: Data?,
                        context: [Exchange], credential: String) throws -> URLRequest {
        let end = settings.baseURL.hasSuffix("/chat/completions") ? "" : "/chat/completions"
        guard let url = URL(string: settings.baseURL + end), url.scheme == "https" else { throw Problem("API 地址无效。") }
        var rows = [[String: Any]]()
        if !settings.prompt.isEmpty { rows.append(["role":"system", "content":settings.prompt]) }
        for turn in context.suffix(settings.contextTurns) {
            rows.append(["role":"user","content":turn.question])
            rows.append(["role":"assistant","content":String(turn.answer.prefix(6000))])
        }
        if let image {
            let blocks: [[String: Any]] = [
                ["type":"text","text":question],
                ["type":"image_url","image_url":["url":"data:image/jpeg;base64," + image.base64EncodedString()]]
            ]
            rows.append(["role":"user","content":blocks])
        } else { rows.append(["role":"user","content":question]) }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: TimeInterval(settings.timeoutSeconds))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        let secret = credential
        if !secret.isEmpty { req.setValue("Bearer " + secret, forHTTPHeaderField: "Authorization") }
        var body: [String: Any] = ["model": settings.model, "messages": rows, "stream": true]
        if let maxTokens = settings.maxTokens { body["max_tokens"] = maxTokens }
        if let temperature = settings.temperature { body["temperature"] = temperature }
        if let topP = settings.topP { body["top_p"] = topP }
        let deepSeek = settings.model.lowercased().contains("deepseek-flash") || settings.model.lowercased().contains("deepseek-v4-flash")
        if settings.slowMode && deepSeek {
            body["thinking"] = ["type": "enabled"]
            body["reasoning_effort"] = "max"
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }
}

@MainActor
final class Conversation: ObservableObject {
    static let main = Conversation()
    @Published private(set) var turn: Exchange?
    @Published private(set) var frozen: String?
    private var worker: Task<Void, Never>?
    private var watcher: Task<Void, Never>?
    private var context: [Exchange] = []
    var changed: (() -> Void)?
    var showing: String { frozen ?? turn?.answer ?? "" }
    var busy: Bool { turn?.status == "streaming" }
    var snapshot: [String: Any] {
        var result = turn?.fields ?? [:]
        result["answer"] = showing
        result["paused"] = frozen != nil
        return result
    }

    func pause(_ value: Bool) {
        if value && frozen == nil { frozen = turn?.answer ?? "" }
        if !value { frozen = nil }
        changed?()
    }
    func reset() {
        stop()
        turn = nil
        frozen = nil
        context = []
        changed?()
    }
    func stop() {
        guard busy, let id = turn?.id else { return }
        worker?.cancel()
        finish(id, status: "stopped")
        Vault.appendLog("stopped request \(id)")
    }
    private func finish(_ id: String, status: String, error: String = "") {
        guard var value = turn, value.id == id, busy else { return }
        watcher?.cancel()
        watcher = nil
        value.status = status
        value.error = error
        if status == "done" {
            context.append(value)
            context = Array(context.suffix(Vault.settings.contextTurns))
        } else { frozen = nil }
        turn = value
        Vault.keep(value)
        Vault.appendLog("\(status) request \(id) chars=\(value.answer.count)")
        if Vault.owner == id { Vault.owner = "" }
        worker = nil
        changed?()
    }

    @discardableResult
    func start(_ text: String, image: Data? = nil, fresh: Bool = false) throws -> String {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { throw Problem("先输入问题。") }
        guard q.count <= 16000 else { throw Problem("问题太长，请缩短到 16000 字以内。") }
        stop()
        if fresh { context.removeAll() }
        let value = Exchange(question: q, image: image != nil)
        let id = value.id
        frozen = nil
        Vault.owner = id
        turn = value
        let options = Vault.settings
        Vault.appendLog("started request \(id) demo=\(options.demo) model=\(options.model)")
        let credential = options.demo ? "" : Vault.key
        let prior = context
        changed?()
        watcher = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard !Task.isCancelled, let self, self.turn?.id == id else { return }
                if Vault.owner != id { self.stop(); return }
            }
        }
        worker = Task { [weak self] in
            guard let self, !Task.isCancelled, self.turn?.id == id else { return }
            do {
                if options.demo {
                    let demo = "这是一段离线演示，没有发送网络请求。\n\n你问的是「\(String(q.prefix(70)))」。\n\n试试暂停阅读，稍等片刻再继续。你可以停止生成，或者直接发送另一条问题。\n\n在设置里填入模型服务并关闭演示，即可获得真实回答。"
                    for char in demo {
                        try await Task.sleep(nanoseconds: 55_000_000)
                        try self.append(String(char), id: id)
                    }
                } else {
                    let req = try ResponseReader.request(settings: options, question: q, image: image, context: prior, credential: credential)
                    let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)
                    defer { session.invalidateAndCancel() }
                    let (bytes, response) = try await session.bytes(for: req)
                    let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard 200..<300 ~= code else {
                        let detail = [401:"请检查 API 密钥。",403:"请检查模型权限。",404:"请检查 API 地址和模型。",429:"请检查额度或稍后重试。"][code] ?? "请检查服务配置。"
                        throw Problem("HTTP \(code) · " + detail)
                    }
                    var raw = ""
                    var streamed = false
                    for try await line in bytes.lines {
                        try Task.checkCancellation()
                        if line.hasPrefix("data:") {
                            streamed = true
                            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                            if payload == "[DONE]" { break }
                            if payload.isEmpty { continue }
                            if let part = try ResponseReader.content(Data(payload.utf8)) { try self.append(part, id: id) }
                        } else if !streamed && !line.hasPrefix(":") && !line.hasPrefix("event:") && !line.hasPrefix("id:") {
                            raw += line
                            if raw.utf8.count > 2_000_000 { throw Problem("返回内容过大。") }
                        }
                    }
                    if !streamed, let content = try ResponseReader.content(Data(raw.utf8)) { try self.append(content, id: id) }
                }
                try Task.checkCancellation()
                if self.turn?.answer.isEmpty != false { throw Problem("没有收到回答，请检查模型和接口格式。") }
                self.finish(id, status: "done")
            } catch {
                if Task.isCancelled { self.finish(id, status: "stopped") }
                else {
                    self.finish(id, status: "failed", error: (error as? Problem)?.message ??
                        (error is URLError ? "网络中断或超时，请检查连接后重试。" : "无法读取返回数据，请检查接口是否兼容 Chat Completions。"))
                    Vault.appendLog("failed request \(id)")
                }
            }
        }
        return id
    }
    private func append(_ text: String, id: String) throws {
        guard !Task.isCancelled, id == turn?.id, busy else { throw CancellationError() }
        guard (turn?.answer.utf8.count ?? 0) + text.utf8.count < 300_000 else { throw Problem("本次回答过长，请分段提问。") }
        turn?.answer.append(text)
        changed?()
    }

    func wait(for id: String, onProgress: ((Int) -> Void)? = nil) async throws -> Exchange {
        do {
            while turn?.id == id && busy {
                try await Task.sleep(nanoseconds: 350_000_000)
                onProgress?(turn?.answer.utf8.count ?? 0)
            }
        } catch {
            if turn?.id == id { stop() }
            throw error
        }
        guard let value = turn, id == value.id else { throw Problem("已切换至其他问题。") }
        if !value.error.isEmpty { throw Problem(value.error) }
        return value
    }

    static func jpeg(_ data: Data) throws -> Data {
        guard data.count <= 25_000_000, let input = UIImage(data: data), min(input.size.width,input.size.height) > 0
        else { throw Problem("请选择小于 25 MB 的有效图片。") }
        let scale = min(1, 1536 / max(input.size.width, input.size.height))
        let size = CGSize(width: input.size.width * scale, height: input.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.82) { _ in
            input.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
