import Foundation
import Security

struct Settings: Codable {
    var baseURL = "https://api.openai.com/v1"
    var model = "gpt-4o-mini"
    var prompt = "请用用户所用的语言回答。先给结论，再解释要点。"
    var mode = "app"
    var modes = ["app"]
    var demo = true
    var saveHistory = true
    var shareEnabled = true
    var font = 22
    var showPreview = false
    var slowMode = false
    var continuousListening = false
    var wakeWords = "你好小智"
    var maxTokens: Int?
    var temperature: Double?
    var topP: Double?
    var historyLimit = 40
    var voiceAutoSend = false
    var contextTurns = 4
    var timeoutSeconds = 90
    var appFont = 17

    var fields: [String: Any] {
        var value: [String: Any] = ["url": baseURL, "model": model, "prompt": prompt, "mode": mode, "modes": modes,
         "demo": demo, "history": saveHistory, "share": shareEnabled,
         "font": font, "preview": showPreview, "slowMode": slowMode, "continuousListening": continuousListening, "wakeWords": wakeWords, "historyLimit": historyLimit, "voiceAutoSend": voiceAutoSend, "contextTurns": contextTurns, "timeoutSeconds": timeoutSeconds, "appFont": appFont, "hasKey": !Vault.key.isEmpty]
        if let maxTokens { value["maxTokens"] = maxTokens }
        if let temperature { value["temperature"] = temperature }
        if let topP { value["topP"] = topP }
        return value
    }

    init() {}
    init(_ data: [String: Any]) throws {
        let raw = (data["url"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let u = URL(string: raw), u.scheme?.lowercased() == "https", u.host != nil,
              u.user == nil, u.password == nil, u.query == nil, u.fragment == nil
        else { throw Problem("请填写 HTTPS API 地址，不含账号、参数或密钥。") }
        baseURL = raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        model = (data["model"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else { throw Problem("请填写模型名称。") }
        prompt = data["prompt"] as? String ?? ""
        mode = data["mode"] as? String ?? "app"
        let requested = (data["modes"] as? [String]) ?? []
        let valid = requested.filter { ["card", "reader", "share", "island", "app", "overlay"].contains($0) }
        modes = valid.reduce(into: [String]()) { result, value in
            if !result.contains(value) { result.append(value) }
        }
        if modes.isEmpty { modes = [mode] }
        if !modes.contains(mode) { mode = modes.first ?? "app" }
        demo = data["demo"] as? Bool ?? true
        saveHistory = data["history"] as? Bool ?? true
        shareEnabled = data["share"] as? Bool ?? true
        font = min(30, max(16, data["font"] as? Int ?? 22))
        showPreview = data["preview"] as? Bool ?? false
        slowMode = data["slowMode"] as? Bool ?? false
        continuousListening = data["continuousListening"] as? Bool ?? false
        wakeWords = data["wakeWords"] as? String ?? "你好小智"
        maxTokens = Self.integer(data["maxTokens"])
        temperature = Self.double(data["temperature"])
        topP = Self.double(data["topP"])
        historyLimit = min(200, max(1, Self.integer(data["historyLimit"]) ?? 40))
        voiceAutoSend = data["voiceAutoSend"] as? Bool ?? false
        contextTurns = min(8, max(0, Self.integer(data["contextTurns"]) ?? 4))
        timeoutSeconds = min(600, max(10, Self.integer(data["timeoutSeconds"]) ?? 90))
        appFont = min(30, max(12, Self.integer(data["appFont"]) ?? 17))
    }

    private static func integer(_ value: Any?) -> Int? {
        if let value = value as? Int { return value }
        if let value = value as? NSNumber { return value.intValue }
        if let value = value as? String { return Int(value.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }

    private static func double(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }

    private enum CodingKeys: String, CodingKey {
        case baseURL, model, prompt, mode, modes, demo, saveHistory, shareEnabled, font, showPreview, slowMode, continuousListening, wakeWords, maxTokens, temperature, topP, historyLimit, voiceAutoSend, contextTurns, timeoutSeconds, appFont
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        baseURL = try values.decodeIfPresent(String.self, forKey: .baseURL) ?? "https://api.openai.com/v1"
        model = try values.decodeIfPresent(String.self, forKey: .model) ?? "gpt-4o-mini"
        prompt = try values.decodeIfPresent(String.self, forKey: .prompt) ?? ""
        mode = try values.decodeIfPresent(String.self, forKey: .mode) ?? "app"
        modes = try values.decodeIfPresent([String].self, forKey: .modes) ?? [mode]
        demo = try values.decodeIfPresent(Bool.self, forKey: .demo) ?? true
        saveHistory = try values.decodeIfPresent(Bool.self, forKey: .saveHistory) ?? true
        shareEnabled = try values.decodeIfPresent(Bool.self, forKey: .shareEnabled) ?? true
        font = try values.decodeIfPresent(Int.self, forKey: .font) ?? 22
        showPreview = try values.decodeIfPresent(Bool.self, forKey: .showPreview) ?? false
        slowMode = try values.decodeIfPresent(Bool.self, forKey: .slowMode) ?? false
        continuousListening = try values.decodeIfPresent(Bool.self, forKey: .continuousListening) ?? false
        wakeWords = try values.decodeIfPresent(String.self, forKey: .wakeWords) ?? "你好小智"
        maxTokens = try values.decodeIfPresent(Int.self, forKey: .maxTokens)
        temperature = try values.decodeIfPresent(Double.self, forKey: .temperature)
        topP = try values.decodeIfPresent(Double.self, forKey: .topP)
        historyLimit = min(200, max(1, try values.decodeIfPresent(Int.self, forKey: .historyLimit) ?? 40))
        voiceAutoSend = try values.decodeIfPresent(Bool.self, forKey: .voiceAutoSend) ?? false
        contextTurns = min(8, max(0, try values.decodeIfPresent(Int.self, forKey: .contextTurns) ?? 4))
        timeoutSeconds = min(600, max(10, try values.decodeIfPresent(Int.self, forKey: .timeoutSeconds) ?? 90))
        appFont = min(30, max(12, try values.decodeIfPresent(Int.self, forKey: .appFont) ?? 17))
    }

    func isEnabled(_ key: String) -> Bool { modes.contains(key) }
}

struct Problem: LocalizedError {
    let message: String
    init(_ value: String) { message = value }
    var errorDescription: String? { message }
}

struct Exchange: Codable, Identifiable {
    var id = UUID().uuidString
    var question: String
    var answer = ""
    var timestamp = Int(Date().timeIntervalSince1970 * 1000)
    var image = false
    var status = "streaming"
    var error = ""
    var fields: [String: Any] {
        ["id": id, "question": question, "answer": answer, "time": timestamp,
         "image": image, "status": status, "error": error]
    }
}

enum Vault {
    static let group = (Bundle.main.object(forInfoDictionaryKey: "XRRAppGroup") as? String) ?? "group.com.enoogo.xrr"
    static let sharedURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    static var defaults: UserDefaults {
        if sharedURL != nil, let suite = UserDefaults(suiteName: group) { return suite }
        return .standard
    }
    static var settings: Settings {
        get {
            guard let data = defaults.data(forKey: "settings"),
                  let value = try? JSONDecoder().decode(Settings.self, from: data) else { return Settings() }
            return value
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "settings") }
    }

    static func list(_ key: String) -> [[String: Any]] {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return value
    }

    static func saveList(_ key: String, _ value: [[String: Any]]) {
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value) else { return }
        defaults.set(data, forKey: key)
    }

    static var profiles: [[String: Any]] {
        get { list("modelProfiles") }
        set { saveList("modelProfiles", newValue) }
    }

    static var templates: [[String: Any]] {
        get { list("taskTemplates") }
        set { saveList("taskTemplates", newValue) }
    }

    static func appendLog(_ message: String) {
        let stamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(stamp)] \(message.prefix(500))"
        var text = defaults.string(forKey: "debugLog") ?? ""
        text.append(line + "\n")
        if text.utf8.count > 120_000 { text = String(text.suffix(100_000)) }
        defaults.set(text, forKey: "debugLog")
    }

    static var debugLog: String { defaults.string(forKey: "debugLog") ?? "" }

    static func clearDebugLog() { defaults.removeObject(forKey: "debugLog") }

    private static var query: [String: Any] {
        var value: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.enoogo.xrr.api",
            kSecAttrAccount as String: "model"
        ]
        if sharedURL != nil { value[kSecAttrAccessGroup as String] = group }
        return value
    }
    static var key: String {
        var q = query
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
    static func setKey(_ value: String) throws {
        if value.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw Problem("无法移除钥匙串中的密钥。") }
            return
        }
        let fields: [String: Any] = [
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
        if status == errSecItemNotFound {
            let item = query.merging(fields) { _, new in new }
            if SecItemAdd(item as CFDictionary, nil) == errSecSuccess { return }
        } else if status == errSecSuccess { return }
        throw Problem("无法写入钥匙串，请检查签名或解锁设备。")
    }

    static func save(_ fields: [String: Any]) throws {
        let selected = try Settings(fields)
        let input = (fields["key"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let changed = selected.baseURL != settings.baseURL
        let clear = fields["clearKey"] as? Bool == true
        if !input.isEmpty { try setKey(input) }
        else if changed || clear { try setKey("") }
        settings = selected
        trimHistory()
        if !selected.saveHistory { clearHistory() }
    }

    // Each entry is its own atomic write. The share extension and host never replace
    // each other's entire conversation list.
    private static let root: URL = {
        let base = sharedURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var folder = base.appendingPathComponent("Turns", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try? folder.setResourceValues(flags)
        return folder
    }()
    private static func files() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
    static func history() -> [Exchange] {
        files().prefix(settings.historyLimit).compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(Exchange.self, from: data)
        }
    }
    static func keep(_ exchange: Exchange) {
        guard settings.saveHistory, !exchange.answer.isEmpty, let data = try? JSONEncoder().encode(exchange) else { return }
        let url = root.appendingPathComponent("\(exchange.timestamp)-\(exchange.id).json")
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
        for old in files().dropFirst(settings.historyLimit) { try? FileManager.default.removeItem(at: old) }
    }
    static func clearHistory() {
        for file in files() { try? FileManager.default.removeItem(at: file) }
    }

    static func trimHistory() {
        for old in files().dropFirst(settings.historyLimit) { try? FileManager.default.removeItem(at: old) }
    }

    static var owner: String {
        get { defaults.string(forKey: "runningID") ?? "" }
        set { defaults.set(newValue, forKey: "runningID") }
    }
}

