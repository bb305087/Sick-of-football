import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let privacyCurtainTag = 0x5EC0

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Zasłona przed migawką w przełączniku aplikacji. Obserwatory, a nie nadpisanie metod
    // SceneDelegate, bo FlutterSceneDelegate sam przekazuje te zdarzenia do Fluttera.
    let center = NotificationCenter.default
    center.addObserver(forName: UIScene.willDeactivateNotification, object: nil, queue: .main) { note in
      guard let window = (note.object as? UIWindowScene)?.windows.first,
            window.viewWithTag(AppDelegate.privacyCurtainTag) == nil else { return }
      let curtain = UIView(frame: window.bounds)
      curtain.tag = AppDelegate.privacyCurtainTag
      curtain.backgroundColor = .systemBackground
      curtain.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      window.addSubview(curtain)
    }
    center.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) { note in
      (note.object as? UIWindowScene)?.windows.first?.viewWithTag(AppDelegate.privacyCurtainTag)?.removeFromSuperview()
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
