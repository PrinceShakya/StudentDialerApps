import 'api_exception.dart';

const _generic = 'Something went wrong. Please try again.';

const _copy = {
  'invalid_phone': 'Enter a valid 10-digit mobile number.',
  'not_registered': "This number isn't registered with any school. Contact your school office.",
  'invalid_otp': "That code didn't work. Check it or request a new one.",
  'too_many_otps': 'Too many codes requested. Try again later.',
  'number_already_saved': 'This number is already saved for your child.',
  'not_primary': 'Only primary contacts can change numbers.',
  'slot_locked': 'Only the school office can change this number.',
  'refill_disabled': "Online recharge isn't available for this school.",
  'gateway_unavailable': 'Payment service is unavailable. Try again in a few minutes.',
  'call_not_ringing': 'This call has already ended.',
};

/// User-facing copy for any error (plan Global Constraints table).
String errorCopy(Object error) {
  if (error is! ApiException) return _generic;
  if (error.network) return 'No internet connection.';
  final known = _copy[error.code];
  if (known != null) return known;
  if (error.status == 429 && error.code == null) return 'Too many attempts. Wait a minute and try again.';
  return _generic;
}
