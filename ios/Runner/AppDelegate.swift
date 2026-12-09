import Flutter
import UIKit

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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RuffleDatabaseSpace") {
      let channel = FlutterMethodChannel(name: "ruffle/database_space", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "availableBytes" else { result(FlutterMethodNotImplemented); return }
        guard let path = call.arguments as? String else {
          result(FlutterError(code: "STORAGE_UNAVAILABLE", message: "Cannot inspect available storage", details: nil)); return
        }
        do {
          let values = try URL(fileURLWithPath: path).resourceValues(forKeys: [.volumeAvailableCapacityKey])
          guard let bytes = values.volumeAvailableCapacity, bytes >= 0 else { throw NSError(domain: "RuffleDatabaseSpace", code: 1) }
          result(bytes)
        } catch { result(FlutterError(code: "STORAGE_UNAVAILABLE", message: "Cannot inspect available storage", details: nil)) }
      }
    }

  }
}
