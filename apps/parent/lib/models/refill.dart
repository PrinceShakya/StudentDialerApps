class RefillStart {
  const RefillStart({required this.orderId, required this.checkoutUrl});
  final int orderId;
  final Uri checkoutUrl;

  factory RefillStart.fromJson(Map<String, dynamic> j) =>
      RefillStart(orderId: (j['order_id'] as num).toInt(), checkoutUrl: Uri.parse(j['checkout_url'] as String));
}

class RefillStatus {
  const RefillStatus({required this.status, required this.amount, required this.creditedMinutes});

  /// pending | processing | success | failed
  final String status;
  final double amount;
  final int creditedMinutes;

  factory RefillStatus.fromJson(Map<String, dynamic> j) => RefillStatus(
        status: j['status'] as String,
        amount: double.parse('${j['amount']}'),
        creditedMinutes: (j['credited_minutes'] as num?)?.toInt() ?? 0,
      );
}
