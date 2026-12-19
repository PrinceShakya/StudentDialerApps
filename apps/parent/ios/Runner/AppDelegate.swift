import Flutter
import PushKit
import UIKit
import flutter_callkit_incoming

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, PKPushRegistryDelegate {
  private var voipRegistry: PKPushRegistry?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let registry = PKPushRegistry(queue: DispatchQueue.main)
    registry.delegate = self
    registry.desiredPushTypes = [.voIP]
    voipRegistry = registry
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  // Missed-call notification while in the foreground.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    CallkitNotificationManager.shared.userNotificationCenter(
      center, willPresent: notification, withCompletionHandler: completionHandler)
  }

  // VoIP token → Dart via CallUi.voipToken(); PushRegistrar sends it to the backend.
  func pushRegistry(_ registry: PKPushRegistry, didUpdate credentials: PKPushCredentials, for type: PKPushType) {
    let token = credentials.token.map { String(format: "%02x", $0) }.joined()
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
    data.appName = "Student Dialer"
    data.duration = 30000  // backend ring timeout
    data.supportsVideo = isVideo
    data.maximumCallGroups = 1
    data.includesCallsInRecents = false
    data.extra = [
      "type": "incoming_call", "call_id": callId, "kind": kind,
      "student_name": student, "school_name": school,
    ]
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.showCallkitIncoming(data, fromPushKit: true) {
      completion()
    }
  }
}
