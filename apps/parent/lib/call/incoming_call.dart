/// A ring from the backend push (`type: incoming_call`). All push values are strings.
class IncomingCall {
  const IncomingCall({required this.callId, required this.kind, required this.studentName, required this.schoolName});

  final String callId;

  /// audio | video
  final String kind;
  final String studentName;
  final String schoolName;

  bool get isVideo => kind == 'video';

  static IncomingCall? fromPush(Map<String, dynamic> data) {
    if (data['type'] != 'incoming_call') return null;
    final id = data['call_id'], kind = data['kind'], student = data['student_name'], school = data['school_name'];
    if (id is! String || kind is! String || student is! String || school is! String || id.isEmpty) return null;
    return IncomingCall(callId: id, kind: kind, studentName: student, schoolName: school);
  }

  Map<String, dynamic> toPush() => {
        'type': 'incoming_call',
        'call_id': callId,
        'kind': kind,
        'student_name': studentName,
        'school_name': schoolName,
      };
}

/// CallKit needs a UUID. Derive it from the numeric call id so native iOS code
/// (AppDelegate) and Dart agree without a lookup: 00000000-0000-4000-8000-<12 digits>.
String callkitUuid(String callId) => '00000000-0000-4000-8000-${callId.padLeft(12, '0')}';
