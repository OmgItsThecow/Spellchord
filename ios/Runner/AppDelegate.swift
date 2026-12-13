import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    configureAudioSession()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SpellchordBridge") {
      let channel = FlutterMethodChannel(
        name: "com.sniffingwizard.spellchord/updater",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "openUrl":
          guard
            let args = call.arguments as? [String: Any],
            let urlString = args["url"] as? String,
            let url = URL(string: urlString)
          else {
            result(false)
            return
          }
          DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:]) { success in
              result(success)
            }
          }
        case "isAppInstalled":
          guard
            let args = call.arguments as? [String: Any],
            let scheme = (args["urlScheme"] as? String) ?? (args["packageName"] as? String)
          else {
            result(false)
            return
          }
          let normalizedScheme = scheme == "com.cowdrums" ? "cowdrums" : scheme
          guard let url = URL(string: "\(normalizedScheme)://") else {
            result(false)
            return
          }
          DispatchQueue.main.async {
            result(UIApplication.shared.canOpenURL(url))
          }
        case "isLowRamDevice":
          let twoGigabytes: UInt64 = 2 * 1024 * 1024 * 1024
          result(ProcessInfo.processInfo.physicalMemory <= twoGigabytes)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  private func configureAudioSession() {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
      try session.setActive(true)
    } catch {
      // Non-fatal; audioplayers manages its own session fallback.
    }
  }
}
