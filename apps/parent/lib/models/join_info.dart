class JoinInfo {
  const JoinInfo({required this.room, required this.url, required this.token});
  final String room;
  final String url;
  final String token;

  factory JoinInfo.fromJson(Map<String, dynamic> j) =>
      JoinInfo(room: j['room'] as String, url: j['livekit_url'] as String, token: j['token'] as String);
}
