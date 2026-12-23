import Flutter
import UIKit
import ActivityKit
import AppIntents
import Foundation

@MainActor
enum NativeHost {
    static var channel: FlutterMethodChannel?
    private static var pending = false
    static func install() {
        let chat = Conversation.main
        chat.changed = {
            guard !pending else { return }
            pending = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 90_000_000)
                pending = false
                ProgressPanel.shared.sync(chat)
                channel?.invokeMethod("update", arguments: state())
            }
        }
    }
    static func state() -> [String: Any] {
        let chat = Conversation.main
        return ["current":chat.snapshot, "floating":Reader.shared.active,
                "notice":ProgressPanel.shared.issue]
    }
    static func attach(_ messenger: FlutterBinaryMessenger) {
        let bridge = FlutterMethodChannel(name: "com.enoogo.xrr/assistant", binaryMessenger: messenger)
        channel = bridge
        install()
        XRRShortcuts.updateAppShortcutParameters()
        bridge.setMethodCallHandler { call, result in
            Task { @MainActor in
                let chat = Conversation.main
                let data = call.arguments as? [String:Any] ?? [:]
                do {
                    switch call.method {
                    case "snapshot":
                        var values = state()
                        values["config"] = Vault.settings.fields
                        values["profiles"] = Vault.profiles
                        values["templates"] = Vault.templates
                        values["turns"] = Vault.history().map(\.fields)
                        values["ios"] = true
                        values["shared"] = Vault.sharedURL != nil
                        values["activities"] = ActivityAuthorizationInfo().areActivitiesEnabled
                        result(values)
                    case "save":
                        let previous = Vault.settings
                        try Vault.save(data)
                        let next = Vault.settings
                        if !next.isEnabled("reader") { Reader.shared.close() }
                        if !next.isEnabled("island") { ProgressPanel.shared.dismiss() }
                        if previous.demo != next.demo || previous.baseURL != next.baseURL ||
                           previous.model != next.model || previous.prompt != next.prompt ||
                           !(data["key"] as? String ?? "").isEmpty || data["clearKey"] as? Bool == true {
                            chat.reset()
                        }
                        result(nil)
                    case "send":
                        try chat.start(data["question"] as? String ?? "", fresh: data["fresh"] as? Bool ?? false)
                        result(state())
                    case "stop": chat.stop(); result(state())
                    case "pause": chat.pause(chat.frozen == nil); Reader.shared.refresh(); result(state())
                    case "reset": chat.reset(); result(state())
                    case "clear": chat.reset(); Vault.clearHistory(); result(nil)
                    case "clearAllData":
                        chat.reset()
                        Reader.shared.close()
                        ProgressPanel.shared.dismiss()
                        Vault.clearHistory()
                        Vault.profiles = []
                        Vault.templates = []
                        Vault.clearDebugLog()
                        try Vault.setKey("")
                        Vault.defaults.removeObject(forKey: "settings")
                        result(nil)
                    case "getLogs": result(Vault.debugLog)
                    case "clearLogs": Vault.clearDebugLog(); result(nil)
                    case "testConnection":
                        if Vault.settings.demo { result("当前为离线演示，没有发送网络请求。") }
                        else {
                            let request = try ResponseReader.request(settings: Vault.settings, question: "Hi", image: nil, context: [], credential: Vault.key)
                            let (_, response) = try await URLSession.shared.data(for: request)
                            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                            result(code >= 200 && code < 300 ? "连接成功（HTTP \(code)）" : "服务返回 HTTP \(code)")
                        }
                    case "saveProfile":
                        var profile = data
                        profile["id"] = profile["id"] as? String ?? UUID().uuidString
                        var profiles = Vault.profiles.filter { ($0["id"] as? String) != (profile["id"] as? String) }
                        profiles.append(profile)
                        Vault.profiles = profiles
                        var values = state()
                        values["profiles"] = Vault.profiles
                        values["templates"] = Vault.templates
                        result(values)
                    case "deleteProfile":
                        let id = data["id"] as? String ?? ""
                        Vault.profiles = Vault.profiles.filter { ($0["id"] as? String) != id }
                        var values = state()
                        values["profiles"] = Vault.profiles
                        values["templates"] = Vault.templates
                        result(values)
                    case "saveTemplate":
                        var template = data
                        template["id"] = template["id"] as? String ?? UUID().uuidString
                        var templates = Vault.templates.filter { ($0["id"] as? String) != (template["id"] as? String) }
                        templates.append(template)
                        Vault.templates = templates
                        var values = state()
                        values["profiles"] = Vault.profiles
                        values["templates"] = Vault.templates
                        result(values)
                    case "deleteTemplate":
                        let id = data["id"] as? String ?? ""
                        Vault.templates = Vault.templates.filter { ($0["id"] as? String) != id }
                        var values = state()
                        values["profiles"] = Vault.profiles
                        values["templates"] = Vault.templates
                        result(values)
                    case "shareText":
                        let text = data["text"] as? String ?? ""
                        let controller = UIActivityViewController(activityItems: [text], applicationActivities: nil)
                        let presenter = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
                        presenter?.present(controller, animated: true)
                        result(nil)
                    case "voice":
                        SpeechInput.shared.toggle { text, error in
                            if let text { channel?.invokeMethod("voiceResult", arguments: text) }
                            if let error { channel?.invokeMethod("voiceError", arguments: error) }
                        }
                        result(true)
                    case "voiceStop":
                        SpeechInput.shared.stop()
                        result(nil)
                    case "floating":
                        guard Vault.settings.isEnabled("reader") else {
                            result(FlutterError(code: "mode", message: "画中画阅读模式未启用。请在设置中开启。", details: nil))
                            break
                        }
                        if Reader.shared.active { Reader.shared.close(); result(nil) }
                        else {
                            Reader.shared.open { error in
                                if let error { result(FlutterError(code:"pip", message:error, details:nil)) }
                                else { result(nil) }
                            }
                        }
                    case "settings":
                        if let url = URL(string:UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url, options: [:], completionHandler: nil)
                        }
                        result(nil)
                    default: result(FlutterMethodNotImplemented)
                    }
                } catch {
                    result(FlutterError(code: "xrr", message: error.localizedDescription, details: nil))
                }
            }
        }
    }
}
