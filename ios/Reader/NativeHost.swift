import Flutter
import UIKit
import ActivityKit
import AppIntents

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
                        values["turns"] = Vault.history().map(\.fields)
                        values["ios"] = true
                        values["shared"] = Vault.sharedURL != nil
                        values["activities"] = ActivityAuthorizationInfo().areActivitiesEnabled
                        result(values)
                    case "save":
                        let previous = Vault.settings
                        try Vault.save(data)
                        let next = Vault.settings
                        if next.mode != "reader" { Reader.shared.close() }
                        if next.mode != "island" { ProgressPanel.shared.dismiss() }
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
                    case "floating":
                        if Reader.shared.active { Reader.shared.close(); result(nil) }
                        else {
                            Reader.shared.open { error in
                                if let error { result(FlutterError(code:"pip", message:error, details:nil)) }
                                else { result(nil) }
                            }
                        }
                    case "settings":
                        if let url = URL(string:UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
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
