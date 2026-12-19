import 'incoming_call.dart';

/// The phone's native call screen (CallKit / ConnectionService), behind an interface for tests.
abstract class CallUi {
  Future<void> showIncoming(IncomingCall call);
  Future<void> end(String callId);
  Future<void> showMissed(IncomingCall? call, String callId);
  Future<String?> voipToken();

  /// PushKit delivered or rotated the VoIP token.
  Stream<void> get voipTokenChanges;
  Stream<CallUiEvent> get events;
}

sealed class CallUiEvent {
  const CallUiEvent();
}

class CallAccepted extends CallUiEvent {
  const CallAccepted(this.call);
  final IncomingCall call;
}

class CallDeclined extends CallUiEvent {
  const CallDeclined(this.callId);
  final String callId;
}

/// Ended from the system UI (e.g. lock-screen hang up) after it was accepted.
class CallEnded extends CallUiEvent {
  const CallEnded(this.callId);
  final String callId;
}
