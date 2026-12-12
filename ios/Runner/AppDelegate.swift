import Flutter
import UIKit
import AVFoundation
import CoreImage

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  private var audioEngine: AVAudioEngine?
  private var audioPlayer: AVAudioPlayerNode?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller = window?.rootViewController as! FlutterViewController
    let beepChannel = FlutterMethodChannel(
      name: "ch.joshuahemmings.wodreplog/beep",
      binaryMessenger: controller.binaryMessenger
    )

    beepChannel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "playBeep":
        let args = call.arguments as? [String: Any]
        let durationMs = args?["durationMs"] as? Int ?? 180
        self?.playBeep(durationMs: durationMs)
        result(nil)
      case "stopBeep":
        self?.stopBeep()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let appInfoChannel = FlutterMethodChannel(
      name: "ch.joshuahemmings.wodreplog/app_info",
      binaryMessenger: controller.binaryMessenger
    )
    appInfoChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "getVersionName":
        result(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let overlayChannel = FlutterMethodChannel(
      name: "ch.joshuahemmings.wodreplog/video_overlay",
      binaryMessenger: controller.binaryMessenger
    )
    overlayChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "embedOverlay":
        ProofOverlayExporter.export(arguments: call.arguments as? [String: Any], result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func playBeep(durationMs: Int) {
    stopBeep()

    let engine = AVAudioEngine()
    let player = AVAudioPlayerNode()
    let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    let frameCount = AVAudioFrameCount(format.sampleRate * Double(durationMs) / 1000.0)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
    buffer.frameLength = frameCount

    if let channel = buffer.floatChannelData?[0] {
      let frequency = 1_475.0
      let amplitude: Float = 0.35
      for frame in 0..<Int(frameCount) {
        let sampleTime = Double(frame) / format.sampleRate
        channel[frame] = sin(Float(2.0 * Double.pi * frequency * sampleTime)) * amplitude
      }
    }

    engine.attach(player)
    engine.connect(player, to: engine.mainMixerNode, format: format)

    do {
      try engine.start()
      player.scheduleBuffer(buffer, at: nil, options: []) { [weak self] in
        DispatchQueue.main.async {
          self?.stopBeep()
        }
      }
      player.play()
      audioEngine = engine
      audioPlayer = player
    } catch {
      stopBeep()
    }
  }

  private func stopBeep() {
    audioPlayer?.stop()
    audioEngine?.stop()
    audioPlayer = nil
    audioEngine = nil
  }
}

/// Burns the proof overlay into a video. All text comes from Dart:
/// `metadataLines` is static and `timerFrames` holds one panel per second.
enum ProofOverlayExporter {
  typealias Line = (label: String, value: String)

  static func export(arguments: [String: Any]?, result: @escaping FlutterResult) {
    guard let inputPath = arguments?["inputPath"] as? String,
          let outputPath = arguments?["outputPath"] as? String,
          !inputPath.isEmpty, !outputPath.isEmpty else {
      result(FlutterError(code: "invalid_args", message: "Missing inputPath or outputPath", details: nil))
      return
    }
    guard FileManager.default.fileExists(atPath: inputPath) else {
      result(FlutterError(code: "missing_input", message: "Input video does not exist", details: inputPath))
      return
    }

    let metadataLines = parseLines(arguments?["metadataLines"])
    let timerFrames = (arguments?["timerFrames"] as? [Any] ?? []).map { parseLines($0) }

    let outputURL = URL(fileURLWithPath: outputPath)
    try? FileManager.default.removeItem(at: outputURL)

    let asset = AVURLAsset(url: URL(fileURLWithPath: inputPath))
    guard let track = asset.tracks(withMediaType: .video).first else {
      result(FlutterError(code: "missing_video_track", message: "The recording has no video track", details: nil))
      return
    }
    let orientation = orientationFor(transform: track.preferredTransform)
    let naturalSize = track.naturalSize
    let renderSize: CGSize
    switch orientation {
    case .left, .right, .leftMirrored, .rightMirrored:
      renderSize = CGSize(width: naturalSize.height, height: naturalSize.width)
    default:
      renderSize = naturalSize
    }

    let renderer = OverlayRenderer(
      size: renderSize,
      metadataLines: metadataLines,
      timerFrames: timerFrames
    )
    let composition = AVMutableVideoComposition(asset: asset) { request in
      var frame = request.sourceImage.oriented(orientation)
      frame = frame.transformed(by: CGAffineTransform(
        translationX: -frame.extent.origin.x,
        y: -frame.extent.origin.y
      ))
      let second = max(0, Int(CMTimeGetSeconds(request.compositionTime)))
      let output = renderer.image(forSecond: second)?.composited(over: frame) ?? frame
      request.finish(with: output.cropped(to: CGRect(origin: .zero, size: renderSize)), context: nil)
    }
    composition.renderSize = renderSize

    guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
      result(FlutterError(code: "overlay_export_failed", message: "Could not create export session", details: nil))
      return
    }
    session.outputURL = outputURL
    session.outputFileType = .mp4
    session.videoComposition = composition
    session.exportAsynchronously {
      DispatchQueue.main.async {
        if session.status == .completed {
          result(outputPath)
        } else {
          result(FlutterError(
            code: "overlay_export_failed",
            message: session.error?.localizedDescription ?? "Failed to embed overlay",
            details: nil
          ))
        }
      }
    }
  }

  private static func parseLines(_ raw: Any?) -> [Line] {
    guard let items = raw as? [Any] else { return [] }
    return items.compactMap { item in
      guard let map = item as? [String: Any] else { return nil }
      let value = map["value"] as? String ?? ""
      if value.trimmingCharacters(in: .whitespaces).isEmpty { return nil }
      return (label: map["label"] as? String ?? "", value: value)
    }
  }

  private static func orientationFor(transform t: CGAffineTransform) -> CGImagePropertyOrientation {
    if t.a == 0 && t.b == 1 && t.c == -1 && t.d == 0 { return .right }
    if t.a == 0 && t.b == -1 && t.c == 1 && t.d == 0 { return .left }
    if t.a == -1 && t.b == 0 && t.c == 0 && t.d == -1 { return .down }
    return .up
  }
}

/// Renders and caches one overlay image per distinct second.
private final class OverlayRenderer {
  private let size: CGSize
  private let metadataLines: [ProofOverlayExporter.Line]
  private let timerFrames: [[ProofOverlayExporter.Line]]
  private var cachedSecond = -1
  private var cachedImage: CIImage?
  private let lock = NSLock()

  init(size: CGSize, metadataLines: [ProofOverlayExporter.Line], timerFrames: [[ProofOverlayExporter.Line]]) {
    self.size = size
    self.metadataLines = metadataLines
    self.timerFrames = timerFrames
  }

  func image(forSecond second: Int) -> CIImage? {
    lock.lock()
    defer { lock.unlock() }
    if second != cachedSecond {
      cachedSecond = second
      cachedImage = draw(second: second)
    }
    return cachedImage
  }

  private func draw(second: Int) -> CIImage? {
    let timerLines = timerFrames.isEmpty ? [] : timerFrames[min(second, timerFrames.count - 1)]
    if timerLines.isEmpty && metadataLines.isEmpty { return nil }

    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = false
    let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      let scale = max(0.70, min(size.width, size.height) / 1080 * 0.96)
      let margin = 24 * scale
      let gap = 16 * scale
      let panelWidth = min(size.width * 0.40, 520 * scale)

      if !timerLines.isEmpty {
        let height = panelHeight(timerLines, width: panelWidth, scale: scale)
        drawPanel(timerLines, in: CGRect(
          x: size.width - panelWidth - margin,
          y: size.height - height - margin,
          width: panelWidth,
          height: height
        ), scale: scale)
      }
      if !metadataLines.isEmpty {
        let reserve = timerLines.isEmpty ? 0 : panelWidth + gap
        let available = size.width - margin * 2 - reserve
        let width = min(panelWidth, max(280 * scale, available))
        let height = panelHeight(metadataLines, width: width, scale: scale)
        drawPanel(metadataLines, in: CGRect(
          x: margin,
          y: size.height - height - margin,
          width: width,
          height: height
        ), scale: scale)
      }
    }
    guard let cgImage = image.cgImage else { return nil }
    return CIImage(cgImage: cgImage)
  }

  private func attributes(scale: CGFloat) -> (label: [NSAttributedString.Key: Any], value: [NSAttributedString.Key: Any]) {
    let label: [NSAttributedString.Key: Any] = [
      .font: UIFont.boldSystemFont(ofSize: 12 * scale),
      .foregroundColor: UIColor(white: 1, alpha: 0.67),
      .kern: 12 * scale * 0.08,
    ]
    let value: [NSAttributedString.Key: Any] = [
      .font: UIFont.boldSystemFont(ofSize: 19 * scale),
      .foregroundColor: UIColor.white,
    ]
    return (label, value)
  }

  private func textHeight(_ text: String, _ attrs: [NSAttributedString.Key: Any], width: CGFloat) -> CGFloat {
    let bounds = (text as NSString).boundingRect(
      with: CGSize(width: width, height: .greatestFiniteMagnitude),
      options: [.usesLineFragmentOrigin, .usesFontLeading],
      attributes: attrs,
      context: nil
    )
    return ceil(bounds.height)
  }

  private func panelHeight(_ lines: [ProofOverlayExporter.Line], width: CGFloat, scale: CGFloat) -> CGFloat {
    let padding = 18 * scale
    let attrs = attributes(scale: scale)
    let contentWidth = width - padding * 2
    var height = padding
    for line in lines {
      height += textHeight(line.label.uppercased(), attrs.label, width: contentWidth) + 4 * scale
      height += textHeight(line.value, attrs.value, width: contentWidth) + 10 * scale
    }
    return height + padding - 10 * scale
  }

  private func drawPanel(_ lines: [ProofOverlayExporter.Line], in rect: CGRect, scale: CGFloat) {
    let padding = 18 * scale
    let attrs = attributes(scale: scale)
    let path = UIBezierPath(roundedRect: rect, cornerRadius: 16 * scale)
    UIColor(white: 0, alpha: 0.59).setFill()
    path.fill()
    UIColor(white: 1, alpha: 0.22).setStroke()
    path.lineWidth = 1.5 * scale
    path.stroke()

    let contentWidth = rect.width - padding * 2
    var y = rect.minY + padding
    for line in lines {
      let label = line.label.uppercased()
      let labelHeight = textHeight(label, attrs.label, width: contentWidth)
      (label as NSString).draw(
        with: CGRect(x: rect.minX + padding, y: y, width: contentWidth, height: labelHeight),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attrs.label,
        context: nil
      )
      y += labelHeight + 4 * scale
      let valueHeight = textHeight(line.value, attrs.value, width: contentWidth)
      (line.value as NSString).draw(
        with: CGRect(x: rect.minX + padding, y: y, width: contentWidth, height: valueHeight),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attrs.value,
        context: nil
      )
      y += valueHeight + 10 * scale
    }
  }
}
