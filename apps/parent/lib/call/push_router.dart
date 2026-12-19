import 'call_ui.dart';
import 'incoming_call.dart';

/// Routes a backend data push to the native call UI.
/// [activeCallId] is the call this phone is already connected to; its cancel is ignored.
Future<void> routePush(Map<String, dynamic> data, CallUi ui, {String? activeCallId}) async {
  switch (data['type']) {
    case 'incoming_call':
      final call = IncomingCall.fromPush(data);
      if (call != null) await ui.showIncoming(call);
    case 'call_cancelled':
      final id = data['call_id'];
      if (id is! String || id == activeCallId) return;
      await ui.end(id);
      if (data['reason'] == 'missed') await ui.showMissed(null, id);
  }
}
