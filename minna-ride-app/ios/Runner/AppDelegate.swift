import Flutter
import GoogleMaps
import UIKit

// Uses the UIScene lifecycle (FlutterSceneDelegate in Info.plist): iOS 27
// refuses to launch apps that haven't adopted it.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Key comes from MAPS_API_KEY in ios/Flutter/Secrets.xcconfig (git-ignored).
    // An empty key still starts the app: the map just shows blank tiles.
    let key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String ?? ""
    GMSServices.provideAPIKey(key)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
