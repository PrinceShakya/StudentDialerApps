class Contact {
  const Contact({required this.id, required this.order, required this.label, required this.isPrimary, required this.hasApp});
  final int id;
  final int order;
  final String label;
  final bool isPrimary;
  final bool hasApp;

  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
        id: (j['id'] as num).toInt(),
        order: (j['order'] as num).toInt(),
        label: j['label'] as String,
        isPrimary: j['is_primary'] as bool? ?? false,
        hasApp: j['has_app'] as bool? ?? false,
      );
}

class LastCall {
  const LastCall({required this.label, required this.kind, required this.at, required this.billedSeconds});
  final String label;
  final String kind;
  final DateTime at;
  final int billedSeconds;

  factory LastCall.fromJson(Map<String, dynamic> j) => LastCall(
        label: j['label'] as String,
        kind: j['kind'] as String,
        at: DateTime.parse(j['at'] as String),
        billedSeconds: (j['billed_seconds'] as num?)?.toInt() ?? 0,
      );
}

/// A calling window today, "HH:mm" in school time.
class CallingWindow {
  const CallingWindow(this.start, this.end);
  final String start;
  final String end;
}

class Dashboard {
  const Dashboard({
    required this.name,
    required this.className,
    required this.studentCode,
    required this.faceLoginEnabled,
    required this.schoolName,
    required this.minutesBalance,
    required this.balance,
    required this.talkMinutes,
    required this.videoMultiplier,
    required this.contacts,
    required this.lastCall,
    required this.hours,
  });

  final String name;
  final String className;
  final String studentCode;
  final bool faceLoginEnabled;
  final String schoolName;
  final int minutesBalance;
  final double balance;
  final int talkMinutes;
  final int videoMultiplier;
  final List<Contact> contacts;
  final LastCall? lastCall;
  final List<CallingWindow> hours;

  factory Dashboard.fromJson(Map<String, dynamic> j) {
    final s = j['student'] as Map<String, dynamic>;
    final w = j['wallet'] as Map<String, dynamic>;
    final contacts = [for (final c in j['contacts'] as List) Contact.fromJson(c as Map<String, dynamic>)]
      ..sort((a, b) => a.order.compareTo(b.order));
    return Dashboard(
      name: s['name'] as String,
      className: (s['class'] as String?) ?? '',
      studentCode: s['student_code'] as String,
      faceLoginEnabled: s['face_login_enabled'] as bool? ?? false,
      schoolName: (j['school'] as Map<String, dynamic>)['name'] as String,
      minutesBalance: (w['minutes_balance'] as num).toInt(),
      balance: (w['balance'] as num).toDouble(),
      talkMinutes: (j['talk_minutes'] as num?)?.toInt() ?? 0,
      videoMultiplier: (w['video_multiplier'] as num?)?.toInt() ?? 2,
      contacts: contacts,
      lastCall: j['last_call'] == null ? null : LastCall.fromJson(j['last_call'] as Map<String, dynamic>),
      hours: [
        for (final h in j['calling_hours_today'] as List)
          CallingWindow((h as Map)['start'] as String, h['end'] as String),
      ],
    );
  }
}
