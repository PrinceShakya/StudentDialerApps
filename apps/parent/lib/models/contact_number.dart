class ContactNumber {
  const ContactNumber({
    required this.order,
    required this.label,
    required this.phone,
    required this.isPrimary,
    required this.hasApp,
    required this.editable,
  });

  final int order;
  final String label;
  final String phone;
  final bool isPrimary;
  final bool hasApp;
  final bool editable;

  factory ContactNumber.fromJson(Map<String, dynamic> j) => ContactNumber(
        order: (j['order'] as num).toInt(),
        label: j['label'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        isPrimary: j['is_primary'] as bool? ?? false,
        hasApp: j['has_app'] as bool? ?? false,
        editable: j['editable'] as bool? ?? false,
      );
}

class NumbersView {
  const NumbersView({required this.numbers, required this.canManage});
  final List<ContactNumber> numbers;
  final bool canManage;

  factory NumbersView.fromJson(Map<String, dynamic> j) => NumbersView(
        numbers: [for (final n in j['numbers'] as List) ContactNumber.fromJson(n as Map<String, dynamic>)],
        canManage: j['can_manage'] as bool? ?? false,
      );
}
