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
    // Google Maps aborts the app the first time a map opens if it was given no key at
    // all. With no key in ios/Flutter/Secrets.xcconfig, pass a placeholder instead: the
    // map then renders blank (as on Android) rather than crashing.
    var key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String ?? ""
    if key.isEmpty || key.hasPrefix("$(") {
      NSLog("Minna Ride: no MAPS_API_KEY in ios/Flutter/Secrets.xcconfig, so the map will be blank.")
      key = "MISSING_MAPS_API_KEY"
    }
    GMSServices.provideAPIKey(key)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
