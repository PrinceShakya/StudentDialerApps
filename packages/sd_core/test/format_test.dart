import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';

void main() {
  test('maskOwnPhone keeps last 3 digits', () {
    expect(maskOwnPhone('9876543210'), '+91 ••••• ••210');
  });
  test('formatPhone groups 10 digits and passes others through', () {
    expect(formatPhone('9876543210'), '+91 98765 43210');
    expect(formatPhone('XXXXXX1234'), 'XXXXXX1234');
  });
  test('formatDuration is m:ss', () {
    expect(formatDuration(125), '2:05');
    expect(formatDuration(0), '0:00');
  });
  test('formatRupees has 2 decimals', () {
    expect(formatRupees(18), '₹ 18.00');
    expect(formatRupees(125.5), '₹ 125.50');
  });
}
