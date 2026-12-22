import UIKit
import os
import AVKit
import CoreMedia
import CoreVideo

/// A visible in-app preview feeds AVKit. No screen capture, private selectors,
/// simulated calls or silent keepalive audio. System PiP can be interrupted.
@MainActor
final class Reader: NSObject, AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate {
    static let shared = Reader()
    private let video = AVSampleBufferDisplayLayer()
    private var controller: AVPictureInPictureController?
    private var timer: Timer?
    private var preview: UIView?
    private var pending: ((String?) -> Void)?
    private var last = ""
    private var lastFrame = Date.distantPast
    private var audioEnabled = false
    private nonisolated let playbackPaused = OSAllocatedUnfairLock(initialState: false)
    var active: Bool { controller?.isPictureInPictureActive == true }

    func open(completion: @escaping (String?) -> Void) {
        guard !active else { completion(nil); return }
        guard pending == nil else { completion("画中画正在启动。"); return }
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            completion("此设备不支持画中画。"); return
        }
        guard let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })?.keyWindow else {
            completion("请返回应用后再开启画中画。"); return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
            try session.setActive(true)
            audioEnabled = true
        } catch { completion("无法启动媒体会话，请稍后再试。"); return }
        let width = min(270.0, window.bounds.width - 40)
        let panel = UIView(frame: CGRect(x: (window.bounds.width - width)/2,
            y: window.safeAreaInsets.top + 66, width: width, height: width * 0.625))
        panel.backgroundColor = .black
        panel.layer.cornerRadius = 18
        panel.clipsToBounds = true
        video.frame = panel.bounds
        panel.layer.addSublayer(video)
        window.addSubview(panel)
        preview = panel
        pending = completion
        var timebase: CMTimebase?
        CMTimebaseCreateWithSourceClock(allocator: kCFAllocatorDefault,
            sourceClock: CMClockGetHostTimeClock(), timebaseOut: &timebase)
        if let base = timebase {
            CMTimebaseSetTime(base, time: .zero)
            CMTimebaseSetRate(base, rate: 1)
            video.controlTimebase = base
        }
        let src = AVPictureInPictureController.ContentSource(sampleBufferDisplayLayer: video, playbackDelegate: self)
        let pip = AVPictureInPictureController(contentSource: src)
        pip.delegate = self
        pip.requiresLinearPlayback = true
        controller = pip
        timer = Timer.scheduledTimer(withTimeInterval: 0.16, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.drawFrame() }
        }
        drawFrame(force: true)
        Task {
            for _ in 0..<28 {
                try? await Task.sleep(nanoseconds: 120_000_000)
                guard controller === pip, pending != nil else { return }
                if pip.isPictureInPicturePossible {
                    pip.startPictureInPicture()
                    try? await Task.sleep(nanoseconds: 3_500_000_000)
                    break
                }
            }
            if controller === pip && !active && pending != nil { clear("系统暂时无法开启画中画，请检查设置或关闭其他视频后重试。") }
        }
    }

    func close() {
        if active { controller?.stopPictureInPicture() }
        else { clear(nil) }
    }
    func refresh() {
        let paused = Conversation.main.frozen != nil
        playbackPaused.withLock { $0 = paused }
        controller?.invalidatePlaybackState()
        drawFrame(force: true)
    }
    private func clear(_ reason: String?) {
        timer?.invalidate()
        timer = nil
        controller?.delegate = nil
        controller = nil
        video.sampleBufferRenderer.flush()
        video.removeFromSuperlayer()
        preview?.removeFromSuperview()
        preview = nil
        if audioEnabled { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        audioEnabled = false
        let callback = pending
        pending = nil
        callback?(reason)
        Conversation.main.changed?()
    }

    private func drawFrame(force: Bool = false) {
        guard controller != nil else { return }
        let chat = Conversation.main
        let paused = chat.frozen != nil
        let changed = playbackPaused.withLock { wasPaused in
            let changed = wasPaused != paused
            wasPaused = paused
            return changed
        }
        if changed { controller?.invalidatePlaybackState() }
        let turn = chat.turn
        let title = chat.frozen != nil ? "阅读暂停" : chat.busy ? "生成中" :
            ["done":"已完成","stopped":"已停止","failed":"请求失败"][turn?.status ?? ""] ?? "等你提问"
        let body = turn?.error.isEmpty == false ? turn!.error :
            !chat.showing.isEmpty ? String(chat.showing.suffix(1300)) :
            (turn?.question ?? "用「询问 XRR」快捷指令发送问题，回答会在这里显示。")
        let signature = title + body
        if !force && signature == last && Date().timeIntervalSince(lastFrame) < 2 { return }
        last = signature
        lastFrame = Date()
        let width = 960, height = 600
        var image: CVPixelBuffer?
        let opts = [kCVPixelBufferCGImageCompatibilityKey:true, kCVPixelBufferCGBitmapContextCompatibilityKey:true] as CFDictionary
        guard CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, opts, &image) == kCVReturnSuccess,
              let image else { return }
        CVPixelBufferLockBaseAddress(image, [])
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(image), width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(image), space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
        else { CVPixelBufferUnlockBaseAddress(image, []); return }
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(ctx)
        UIColor(red: 0.055, green: 0.10, blue: 0.15, alpha: 1).setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: 960, height: 600))
        (("XRR   /   " + title) as NSString).draw(at: CGPoint(x: 44,y: 28), withAttributes: [
            .font:UIFont.boldSystemFont(ofSize: 34), .foregroundColor:UIColor.systemMint])
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 7
        paragraph.lineBreakMode = .byCharWrapping
        let attr: [NSAttributedString.Key:Any] = [
            .font:UIFont.systemFont(ofSize: CGFloat(Vault.settings.font) * 2.2,weight: .medium),
            .foregroundColor:UIColor.white,.paragraphStyle:paragraph
        ]
        let text = body as NSString
        let flags: NSStringDrawingOptions = [.usesLineFragmentOrigin,.usesFontLeading]
        let full = ceil(text.boundingRect(with: CGSize(width: 872,height: 100000), options: flags, attributes: attr, context:nil).height)
        ctx.clip(to: CGRect(x: 44,y: 100,width: 872,height: 465))
        text.draw(with:CGRect(x: 44,y: min(100,563 - full),width: 872,height: full+5),options: flags,attributes: attr,context:nil)
        UIGraphicsPopContext()
        CVPixelBufferUnlockBaseAddress(image, [])
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: image, formatDescriptionOut: &format) == noErr,
              let format else { return }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1,timescale: 6),
            presentationTimeStamp: video.controlTimebase.map { CMTimebaseGetTime($0) } ?? .zero, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: image, formatDescription: format,
                sampleTiming: &timing, sampleBufferOut: &sample) == noErr, let sample else { return }
        if video.sampleBufferRenderer.status == .failed { video.sampleBufferRenderer.flush() }
        if video.sampleBufferRenderer.isReadyForMoreMediaData { video.sampleBufferRenderer.enqueue(sample) }
    }

    // Delegate queries can arrive off the main actor. Keep synchronous queries
    // lock-protected, and route all UIKit and conversation changes to the main actor.
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ pip: AVPictureInPictureController) {
        Task { @MainActor in
            guard self.controller === pip else { return }
            self.preview?.isUserInteractionEnabled = false
            self.preview?.alpha = 0
            let callback = self.pending
            self.pending = nil
            callback?(nil)
            Conversation.main.changed?()
        }
    }
    nonisolated func pictureInPictureController(_ pip: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
        let reason = error.localizedDescription
        Task { @MainActor in
            if self.controller === pip { self.clear("画中画未启动：" + reason) }
        }
    }
    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pip: AVPictureInPictureController) {
        Task { @MainActor in
            if self.controller === pip { self.clear(nil) }
        }
    }
    nonisolated func pictureInPictureController(_ pip: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completion: @escaping (Bool)->Void) {
        Task { @MainActor in completion(true) }
    }
    nonisolated func pictureInPictureController(_ pip: AVPictureInPictureController, setPlaying playing: Bool) {
        Task { @MainActor in
            guard self.controller === pip else { return }
            Conversation.main.pause(!playing)
            self.refresh()
        }
    }
    nonisolated func pictureInPictureControllerIsPlaybackPaused(_ pip: AVPictureInPictureController) -> Bool {
        playbackPaused.withLock { $0 }
    }
    nonisolated func pictureInPictureControllerTimeRangeForPlayback(_ pip: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: .positiveInfinity)
    }
    nonisolated func pictureInPictureController(_ pip: AVPictureInPictureController, didTransitionToRenderSize size: CMVideoDimensions) {
        Task { @MainActor in
            if self.controller === pip { self.drawFrame(force: true) }
        }
    }
    nonisolated func pictureInPictureController(_ pip: AVPictureInPictureController, skipByInterval interval: CMTime, completion: @escaping () -> Void) {
        completion()
    }
}
