import 'dart:async';

import 'package:sd_parent/call/call_ui.dart';
import 'package:sd_parent/call/incoming_call.dart';

class FakeCallUi implements CallUi {
  final log = <String>[];
  final shown = <IncomingCall>[];
  final _events = StreamController<CallUiEvent>.broadcast(sync: true);
  String? token = 'voip-1';

  void emit(CallUiEvent e) => _events.add(e);

  @override
  Future<void> showIncoming(IncomingCall call) async {
    shown.add(call);
    log.add('show:${call.callId}');
  }

  @override
  Future<void> end(String callId) async => log.add('end:$callId');

  @override
  Future<void> showMissed(IncomingCall? call, String callId) async => log.add('missed:$callId');

  @override
  Future<String?> voipToken() async => token;

  @override
  Stream<CallUiEvent> get events => _events.stream;

  @override
  Stream<void> get voipTokenChanges => const Stream.empty();
}
