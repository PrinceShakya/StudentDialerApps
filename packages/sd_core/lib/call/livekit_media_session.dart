import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:livekit_client/livekit_client.dart';

import 'media_session.dart';

class LiveKitMediaSession implements MediaSession {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  final _events = StreamController<MediaEvent>.broadcast();
  CameraPosition _position = CameraPosition.front;

  @override
  Stream<MediaEvent> get events => _events.stream;

  @override
  Future<void> connect(String url, String token, {required bool video}) async {
    final room = Room(
      roomOptions: const RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        // Spec: video capped around 640×480 / ~500 kbps for school Wi-Fi and mobile data.
        defaultCameraCaptureOptions: CameraCaptureOptions(params: VideoParametersPresets.h480_43),
        defaultVideoPublishOptions: VideoPublishOptions(
          simulcast: false,
          videoEncoding: VideoEncoding(maxBitrate: 500 * 1000, maxFramerate: 20),
        ),
      ),
    );
    _room = room;
    _listener = room.createListener()
      ..on<ParticipantConnectedEvent>((_) => _events.add(MediaEvent.remoteJoined))
      ..on<ParticipantDisconnectedEvent>((_) => _events.add(MediaEvent.remoteLeft))
      ..on<RoomDisconnectedEvent>((_) => _events.add(MediaEvent.disconnected))
      ..on<TrackSubscribedEvent>((_) => _events.add(MediaEvent.tracksChanged))
      ..on<TrackUnsubscribedEvent>((_) => _events.add(MediaEvent.tracksChanged))
      ..on<LocalTrackPublishedEvent>((_) => _events.add(MediaEvent.tracksChanged));
    await room.connect(url, token);
    await room.localParticipant?.setMicrophoneEnabled(true);
    if (video) await room.localParticipant?.setCameraEnabled(true);
    if (room.remoteParticipants.isNotEmpty) _events.add(MediaEvent.remoteJoined);
  }

  @override
  Future<void> setMic(bool on) async => _room?.localParticipant?.setMicrophoneEnabled(on);

  @override
  Future<void> setCamera(bool on) async => _room?.localParticipant?.setCameraEnabled(on);

  @override
  Future<void> switchCamera() async {
    final track = _localVideoTrack();
    if (track == null) return;
    _position = _position.switched();
    await track.setCameraPosition(_position);
  }

  @override
  Future<void> setSpeaker(bool on) async => _room?.setSpeakerOn(on);

  @override
  Future<void> disconnect() async {
    await _listener?.dispose();
    _listener = null;
    await _room?.disconnect();
    await _room?.dispose();
    _room = null;
  }

  LocalVideoTrack? _localVideoTrack() {
    final t = _room?.localParticipant?.videoTrackPublications.firstOrNull?.track;
    return t is LocalVideoTrack ? t : null;
  }

  @override
  Widget? remoteVideo() {
    final pubs = _room?.remoteParticipants.values.firstOrNull?.videoTrackPublications;
    final t = pubs?.where((p) => p.subscribed && !p.muted).firstOrNull?.track;
    return t == null ? null : VideoTrackRenderer(t, fit: VideoViewFit.cover);
  }

  @override
  Widget? localVideo() {
    final t = _localVideoTrack();
    return t == null ? null : VideoTrackRenderer(t, fit: VideoViewFit.cover, mirrorMode: VideoViewMirrorMode.mirror);
  }
}
