import Flutter
import UIKit
import AVFoundation
import Speech

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "XRRNativeHost") {
      NativeHost.attach(registrar.messenger())
    }
  }
}

@MainActor
final class SpeechInput: NSObject {
  static let shared = SpeechInput()
  private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
  private let engine = AVAudioEngine()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var callback: ((String?, String?) -> Void)?
  private var timeout: Task<Void, Never>?

  func toggle(_ callback: @escaping (String?, String?) -> Void) {
    if engine.isRunning { stop(); callback(nil, "语音输入已停止"); return }
    self.callback = callback
    SFSpeechRecognizer.requestAuthorization { [weak self] status in
      Task { @MainActor in
        guard let self else { return }
        guard status == .authorized else { callback(nil, "语音识别权限未授权"); return }
        self.start()
      }
    }
  }

  private func start() {
    do {
      let audio = AVAudioSession.sharedInstance()
      try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
      try audio.setActive(true, options: .notifyOthersOnDeactivation)
      let input = engine.inputNode
      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      self.request = request
      task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
        Task { @MainActor in
          guard let self else { return }
          if let text = result?.bestTranscription.formattedString, !text.isEmpty { self.callback?(text, nil) }
          if result?.isFinal == true || error != nil { self.stop() }
        }
      }
      let format = input.outputFormat(forBus: 0)
      input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in request?.append(buffer) }
      engine.prepare(); try engine.start()
      timeout = Task { @MainActor in
        try? await Task.sleep(nanoseconds: 15_000_000_000)
        if !Task.isCancelled { self.stop() }
      }
    } catch {
      stop(); callback?(nil, "无法启动麦克风：\(error.localizedDescription)")
    }
  }

  func stop() {
    timeout?.cancel(); timeout = nil
    if engine.isRunning { engine.stop(); engine.inputNode.removeTap(onBus: 0) }
    request?.endAudio(); request = nil
    task?.cancel(); task = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    callback = nil
  }
}
