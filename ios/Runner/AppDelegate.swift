import Flutter
import UIKit
import GoogleMaps
import GoogleMobileAds

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let photoPicker = PhotoPicker()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Key is read from Info.plist, whose value comes from the gitignored
    // ios/Flutter/Maps.xcconfig, so it is not committed.
    if let key = Bundle.main.object(forInfoDictionaryKey: "MapsApiKey") as? String,
       !key.isEmpty, key != "$(MAPS_API_KEY)" {
      GMSServices.provideAPIKey(key)
    }
    // From version 13.12.0 Google's ads software reads the phone's
    // approximate location whenever the app has location permission. The
    // app asks for location only to save it with a photo taken in the app,
    // and the privacy policy says the ads work out location from the IP
    // address, so this stays off. Set before Dart starts the ads software.
    MobileAds.shared.requestConfiguration.coarseLocationCollectionEnabled = false
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PhotoPicker") {
      FlutterMethodChannel(name: PhotoPicker.channelName, binaryMessenger: registrar.messenger())
        .setMethodCallHandler(photoPicker.handle)
    }
  }
}
