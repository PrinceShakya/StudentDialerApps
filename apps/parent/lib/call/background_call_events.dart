import 'package:flutter/widgets.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import 'incoming_call.dart';

/// Call-UI actions taken while no UI isolate is running (app closed).
/// Accept is handled by the app's cold start; only Decline needs the backend here.
Future<void> handleBackgroundCallEvent(CallEvent event, ParentApi api) async {
  if (event is! CallEventActionCallDecline) return;
  final call = IncomingCall.fromPush(Map<String, dynamic>.from(event.callKitParams.extra ?? const {}));
  if (call == null) return;
  try {
    await api.declineCall(int.parse(call.callId));
  } catch (_) {
    // The ring times out server-side anyway.
  }
}

/// Entry point registered with FlutterCallkitIncoming.onBackgroundMessage.
@pragma('vm:entry-point')
Future<void> callkitBackgroundHandler(CallEvent event) async {
  WidgetsFlutterBinding.ensureInitialized();
  const base = String.fromEnvironment('API_BASE_URL');
  if (base.isEmpty) return;
  await handleBackgroundCallEvent(
    event,
    ParentApi(ApiClient(baseUrl: Uri.parse(base), tokens: SecureTokenStore())),
  );
}
