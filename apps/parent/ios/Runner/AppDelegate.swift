import CallKit
import Flutter
import PushKit
import UIKit
import flutter_callkit_incoming

@main
@objc class AppDelegate: FlutterAppDelegate, PKPushRegistryDelegate {
  private var voipRegistry: PKPushRegistry?

  /// Started at launch, not when a scene connects: a VoIP push can launch the app in the
  /// background with no scene, and the call plugin must already be registered to report it.
  /// SceneDelegate shows this engine instead of creating an implicit one.
  let engine = FlutterEngine(name: "main")

  /// Used only if the plugin is somehow missing: iOS kills apps that get a VoIP push
  /// without reporting a call, and eventually stops delivering them.
  private lazy var fallbackProvider = CXProvider(configuration: CXProviderConfiguration())

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    engine.run()
    GeneratedPluginRegistrant.register(with: engine)
    let registry = PKPushRegistry(queue: DispatchQueue.main)
    registry.delegate = self
    registry.desiredPushTypes = [.voIP]
    voipRegistry = registry
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Missed-call notification while in the foreground.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    // Cancels are handled in Dart (ends the ring, shows one missed-call notice); don't show the raw alert too.
    if notification.request.content.userInfo["type"] as? String == "call_cancelled" {
      completionHandler([])
      return
    }
    CallkitNotificationManager.shared.userNotificationCenter(
      center, willPresent: notification, withCompletionHandler: completionHandler)
  }

  // VoIP token → Dart via CallUi.voipToken(); PushRegistrar sends it to the backend.
  func pushRegistry(_ registry: PKPushRegistry, didUpdate credentials: PKPushCredentials, for type: PKPushType) {
    let token = credentials.token.map { String(format: "%02x", $0) }.joined()
    // Same key the plugin reads in getDevicePushTokenVoIP(), so the token survives a missing plugin.
    UserDefaults.standard.set(token, forKey: "DevicePushTokenVoIP")
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP(token)
  }

  func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP("")
  }

  /// Backend ring (CallPushService): top-level keys type, call_id, kind, student_name, school_name.
  /// iOS kills apps that receive a VoIP push without reporting a call, so always report one.
  func pushRegistry(
    _ registry: PKPushRegistry,
    didReceiveIncomingPushWith payload: PKPushPayload,
    for type: PKPushType,
    completion: @escaping () -> Void
  ) {
    guard type == .voIP else { return completion() }
    let p = payload.dictionaryPayload
    let callId = p["call_id"] as? String ?? "0"
    let kind = p["kind"] as? String ?? "audio"
    let student = p["student_name"] as? String ?? "Your child"
    let school = p["school_name"] as? String ?? ""
    let isVideo = kind == "video"

    // Same mapping as Dart callkitUuid(): 00000000-0000-4000-8000-<call_id padded to 12>.
    let padded = String(repeating: "0", count: max(0, 12 - callId.count)) + callId
    let data = flutter_callkit_incoming.Data(
      id: "00000000-0000-4000-8000-\(padded)",
      nameCaller: student,
      handle: "\(school) · \(isVideo ? "Video" : "Audio") call",
      type: isVideo ? 1 : 0)
    data.appName = "Smart Student Dialer"
    data.duration = 30000  // backend ring timeout
    data.supportsVideo = isVideo
    data.maximumCallGroups = 1
    data.includesCallsInRecents = false
    data.extra = [
      "type": "incoming_call", "call_id": callId, "kind": kind,
      "student_name": student, "school_name": school,
    ]
    guard let plugin = SwiftFlutterCallkitIncomingPlugin.sharedInstance else {
      // Report and end at once so completion() always follows a reported call.
      let uuid = UUID(uuidString: data.uuid) ?? UUID()
      let update = CXCallUpdate()
      update.remoteHandle = CXHandle(type: .generic, value: student)
      fallbackProvider.reportNewIncomingCall(with: uuid, update: update) { _ in
        self.fallbackProvider.reportCall(with: uuid, endedAt: nil, reason: .failed)
        completion()
      }
      return
    }
    plugin.showCallkitIncoming(data, fromPushKit: true) {
      completion()
    }
  }
}
