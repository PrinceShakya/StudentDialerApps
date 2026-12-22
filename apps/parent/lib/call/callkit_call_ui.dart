import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';

import 'call_ui.dart';
import 'incoming_call.dart';

const ringMillis = 30000; // matches the backend ring timeout

class CallkitCallUi implements CallUi {
  static CallKitParams params(IncomingCall c, {String? caller}) => CallKitParams(
        id: callkitUuid(c.callId),
        nameCaller: caller ?? c.studentName,
        appName: 'Smart Student Dialer',
        handle: '${c.schoolName} · ${c.isVideo ? 'Video' : 'Audio'} call',
        type: c.isVideo ? 1 : 0,
        duration: ringMillis,
        extra: c.toPush(),
        missedCallNotification: const NotificationParams(
          showNotification: true,
          subtitle: 'Missed call',
          isShowCallback: false,
        ),
        android: const AndroidParams(
          isCustomNotification: true,
          isShowLogo: true,
          isShowFullLockedScreen: true,
          backgroundColor: '#035352',
          actionColor: '#F3E8BC',
          textColor: '#ffffff',
          incomingCallNotificationChannelName: 'Incoming calls',
          missedCallNotificationChannelName: 'Missed calls',
          textAccept: 'Accept',
          textDecline: 'Decline',
        ),
        ios: IOSParams(
          handleType: 'generic',
          supportsVideo: c.isVideo,
          maximumCallGroups: 1,
          maximumCallsPerCallGroup: 1,
          includesCallsInRecents: false,
        ),
      );

  static IncomingCall? _fromParams(CallKitParams p) =>
      IncomingCall.fromPush(Map<String, dynamic>.from(p.extra ?? const {}));

  @override
  Future<void> showIncoming(IncomingCall call) => FlutterCallkitIncoming.showCallkitIncoming(params(call));

  @override
  Future<void> end(String callId) => FlutterCallkitIncoming.endCall(callkitUuid(callId));

  @override
  Future<void> showMissed(IncomingCall? call, String callId) => FlutterCallkitIncoming.showMissCallNotification(
        params(call ?? IncomingCall(callId: callId, kind: 'audio', studentName: 'Your child', schoolName: 'School')),
      );

  @override
  Future<String?> voipToken() async {
    final t = await FlutterCallkitIncoming.getDevicePushTokenVoIP();
    return (t == null || t.isEmpty) ? null : t;
  }

  @override
  Stream<void> get voipTokenChanges =>
      FlutterCallkitIncoming.onEvent.where((e) => e is CallEventActionDidUpdateDevicePushTokenVoip);

  @override
  Stream<CallUiEvent> get events => FlutterCallkitIncoming.onEvent.expand((e) sync* {
        switch (e) {
          case CallEventActionCallAccept(:final callKitParams):
            final c = _fromParams(callKitParams);
            if (c != null) yield CallAccepted(c);
          case CallEventActionCallDecline(:final callKitParams):
            final c = _fromParams(callKitParams);
            if (c != null) yield CallDeclined(c.callId);
          case CallEventActionCallEnded(:final callKitParams):
            final c = _fromParams(callKitParams);
            if (c != null) yield CallEnded(c.callId);
          default:
            break;
        }
      });
}
