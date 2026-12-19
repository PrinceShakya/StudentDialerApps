String maskOwnPhone(String tenDigits) => '+91 ••••• ••${tenDigits.substring(tenDigits.length - 3)}';

String formatPhone(String p) =>
    RegExp(r'^\d{10}$').hasMatch(p) ? '+91 ${p.substring(0, 5)} ${p.substring(5)}' : p;

String formatDuration(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

String formatRupees(double v) => '₹ ${v.toStringAsFixed(2)}';
