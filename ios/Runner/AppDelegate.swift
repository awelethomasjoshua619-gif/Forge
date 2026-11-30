import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

  private var privacyWindow: UIWindow?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(showPrivacyCover),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(hidePrivacyCover),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  @objc private func showPrivacyCover() {
    guard privacyWindow == nil else { return }
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first
    guard let windowScene = scene else { return }
    let win = UIWindow(windowScene: windowScene)
    win.windowLevel = .alert + 1
    let vc = UIViewController()
    vc.view.backgroundColor = UIColor(red: 0.098, green: 0.102, blue: 0.110, alpha: 1)
    let logo = UILabel()
    logo.text = "FORGE"
    logo.font = UIFont.boldSystemFont(ofSize: 32)
    logo.textColor = UIColor(red: 0.722, green: 0.529, blue: 0.333, alpha: 1)
    logo.translatesAutoresizingMaskIntoConstraints = false
    vc.view.addSubview(logo)
    NSLayoutConstraint.activate([
      logo.centerXAnchor.constraint(equalTo: vc.view.centerXAnchor),
      logo.centerYAnchor.constraint(equalTo: vc.view.centerYAnchor),
    ])
    win.rootViewController = vc
    win.makeKeyAndVisible()
    privacyWindow = win
  }

  @objc private func hidePrivacyCover() {
    privacyWindow?.isHidden = true
    privacyWindow = nil
  }
}
