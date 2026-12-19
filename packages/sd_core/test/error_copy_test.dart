import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';

void main() {
  ApiException e(String? code, [int status = 422]) => ApiException(status, code: code);
  const generic = 'Something went wrong. Please try again.';

  final table = {
    'invalid_phone': 'Enter a valid 10-digit mobile number.',
    'not_registered': "This number isn't registered with any school. Contact your school office.",
    'invalid_otp': "That code didn't work. Check it or request a new one.",
    'too_many_otps': 'Too many codes requested. Try again later.',
    'number_already_saved': 'This number is already saved for your child.',
    'not_primary': 'Only primary contacts can change numbers.',
    'slot_locked': 'Only the school office can change this number.',
    'invalid_order': generic,
    'refill_disabled': "Online recharge isn't available for this school.",
    'gateway_unavailable': 'Payment service is unavailable. Try again in a few minutes.',
    'call_not_ringing': 'This call has already ended.',
  };
  table.forEach((code, copy) {
    test('$code copy', () => expect(errorCopy(e(code)), copy));
  });

  test('429 without code', () => expect(errorCopy(e(null, 429)), 'Too many attempts. Wait a minute and try again.'));
  test('network error', () => expect(errorCopy(const ApiException(0, network: true)), 'No internet connection.'));
  test('unknown code', () => expect(errorCopy(e('weird')), generic));
  test('non api error', () => expect(errorCopy(StateError('x')), generic));
}
