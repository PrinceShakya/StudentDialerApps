class RefillPack {
  const RefillPack({required this.amount, required this.label, required this.totalMinutes});
  final double amount;
  final String label;
  final int totalMinutes;

  factory RefillPack.fromJson(Map<String, dynamic> j) => RefillPack(
        amount: (j['amount'] as num).toDouble(),
        label: j['label'] as String? ?? '',
        totalMinutes: (j['total_minutes'] as num?)?.toInt() ?? 0,
      );
}

class RefillOptions {
  const RefillOptions({required this.packs, required this.allowCustomAmount});
  final List<RefillPack> packs;
  final bool allowCustomAmount;

  factory RefillOptions.fromJson(Map<String, dynamic>? j) => RefillOptions(
        packs: [for (final p in (j?['packs'] as List? ?? const [])) RefillPack.fromJson(p as Map<String, dynamic>)],
        allowCustomAmount: j?['allow_custom_amount'] as bool? ?? false,
      );
}

class Child {
  const Child({
    required this.id,
    required this.name,
    required this.className,
    required this.studentCode,
    required this.schoolName,
    required this.isPrimary,
    required this.minutesBalance,
    required this.balance,
    required this.talkMinutes,
    required this.lowBalance,
    required this.refillEnabled,
    required this.refill,
  });

  final int id;
  final String name;
  final String className;
  final String studentCode;
  final String schoolName;
  final bool isPrimary;
  final double minutesBalance;
  final double balance;
  final int talkMinutes;
  final bool lowBalance;
  final bool refillEnabled;
  final RefillOptions refill;

  factory Child.fromJson(Map<String, dynamic> j) {
    final wallet = j['wallet'] as Map<String, dynamic>;
    return Child(
      id: j['id'] as int,
      name: j['name'] as String,
      className: j['class'] as String? ?? '',
      studentCode: '${j['student_code'] ?? ''}',
      schoolName: (j['school'] as Map<String, dynamic>)['name'] as String,
      isPrimary: j['is_primary'] as bool,
      minutesBalance: (wallet['minutes_balance'] as num).toDouble(),
      balance: (wallet['balance'] as num).toDouble(),
      talkMinutes: (j['talk_minutes'] as num?)?.toInt() ?? 0,
      lowBalance: j['low_balance'] as bool,
      refillEnabled: j['refill_enabled'] as bool,
      refill: RefillOptions.fromJson(j['refill'] as Map<String, dynamic>?),
    );
  }
}
