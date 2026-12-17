import Flutter
import UIKit

class GameFlutterViewController: FlutterViewController {
  override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
    let orientations = super.supportedInterfaceOrientations
    // Flutter starts with an unrestricted mask. Keep iPhone portrait until
    // the host sends a route-specific mask; leave the iPad controller alone.
    if UIDevice.current.userInterfaceIdiom == .phone && orientations == .all {
      return .portrait
    }
    return orientations
  }
}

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

    let deviceChannel = FlutterMethodChannel(
      name: "ljy.app.game/device",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    deviceChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "isPhone":
        result(UIDevice.current.userInterfaceIdiom == .phone)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
