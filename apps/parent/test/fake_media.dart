import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sd_core/sd_core.dart';

class FakeMediaSession implements MediaSession {
  final log = <String>[];
  final _events = StreamController<MediaEvent>.broadcast(sync: true);
  void emit(MediaEvent e) => _events.add(e);

  @override
  Future<void> connect(String url, String token, {required bool video}) async => log.add('connect:$url:$token:$video');
  @override
  Future<void> setMic(bool on) async => log.add('mic:$on');
  @override
  Future<void> setCamera(bool on) async => log.add('camera:$on');
  @override
  Future<void> switchCamera() async => log.add('switch');
  @override
  Future<void> setSpeaker(bool on) async => log.add('speaker:$on');
  @override
  Future<void> disconnect() async => log.add('disconnect');
  @override
  Stream<MediaEvent> get events => _events.stream;
  @override
  Widget? remoteVideo() => null;
  @override
  Widget? localVideo() => null;
}
