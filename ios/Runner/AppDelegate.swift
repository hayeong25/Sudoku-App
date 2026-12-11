import Dispatch
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let gameStore = IOSGameStore()
  private let gameStoreQueue = DispatchQueue(label: "dev.sudoku.offline.game_store")

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "dev.sudoku.offline/game_store",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    channel.setMethodCallHandler { [store = gameStore, queue = gameStoreQueue] call, result in
      let operation: () throws -> String?
      switch call.method {
      case "readSnapshot":
        guard call.arguments == nil else {
          result(FlutterError(code: "invalid_arguments", message: nil, details: nil))
          return
        }
        operation = store.readSnapshot
      case "readProfile":
        operation = store.readProfile
      case "writeProfile":
        guard let profile = call.arguments as? String else {
          result(FlutterError(code: "invalid_arguments", message: nil, details: nil))
          return
        }
        operation = {
          try store.writeProfile(profile)
          return nil
        }
      case "writeSnapshot", "resetSnapshot":
        guard let snapshot = call.arguments as? String else {
          result(FlutterError(code: "invalid_arguments", message: nil, details: nil))
          return
        }
        let save = call.method == "resetSnapshot" ? store.resetSnapshot : store.writeSnapshot
        operation = {
          try save(snapshot)
          return nil
        }
      default:
        result(FlutterMethodNotImplemented)
        return
      }

      queue.async {
        do {
          result(try operation())
        } catch IOSGameStore.ReadError.invalidUTF8 {
          result(FlutterError(code: "unreadable_save", message: nil, details: nil))
        } catch {
          result(FlutterError(code: "storage_io", message: nil, details: nil))
        }
      }
    }
  }
}
