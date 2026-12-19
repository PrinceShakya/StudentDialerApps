import 'package:flutter/widgets.dart';

enum MediaEvent { remoteJoined, remoteLeft, disconnected, tracksChanged }

/// One 1:1 call's media. LiveKit in the apps, a fake in tests. Shared with the kiosk app.
abstract class MediaSession {
  Future<void> connect(String url, String token, {required bool video});
  Future<void> setMic(bool on);
  Future<void> setCamera(bool on);
  Future<void> switchCamera();
  Future<void> setSpeaker(bool on);
  Future<void> disconnect();
  Stream<MediaEvent> get events;
  Widget? remoteVideo();
  Widget? localVideo();
}
