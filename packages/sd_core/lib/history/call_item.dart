class CallItem {
  const CallItem({
    required this.label,
    required this.kind,
    required this.status,
    required this.rungAt,
    required this.billedSeconds,
    required this.cost,
    this.studentId,
  });

  final String label;
  final String kind;
  final String status;
  final DateTime rungAt;
  final int billedSeconds;
  final double cost;
  final int? studentId;

  factory CallItem.fromJson(Map<String, dynamic> j) => CallItem(
        label: j['label'] as String,
        kind: j['kind'] as String,
        status: j['status'] as String,
        rungAt: DateTime.parse(j['rung_at'] as String),
        billedSeconds: (j['billed_seconds'] as num?)?.toInt() ?? 0,
        cost: (j['cost'] as num?)?.toDouble() ?? 0,
        studentId: (j['student_id'] as num?)?.toInt(),
      );
}

class CallPage {
  const CallPage({required this.items, required this.currentPage, required this.lastPage});
  final List<CallItem> items;
  final int currentPage;
  final int lastPage;

  /// Laravel paginator: page fields at top level, or under `meta` for resources.
  factory CallPage.fromJson(Map<String, dynamic> j) {
    final meta = (j['meta'] as Map<String, dynamic>?) ?? j;
    return CallPage(
      items: [for (final c in j['data'] as List) CallItem.fromJson(c as Map<String, dynamic>)],
      currentPage: (meta['current_page'] as num).toInt(),
      lastPage: (meta['last_page'] as num).toInt(),
    );
  }
}

const statusLabels = {
  'ended': 'Answered',
  'ended_no_balance': 'Cut off (balance)',
  'missed': 'Missed',
  'declined': 'Declined',
  'failed': 'Failed',
  'ringing': 'In progress',
  'answered': 'In progress',
};

String statusLabel(String status) => statusLabels[status] ?? status;
