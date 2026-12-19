import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/copy/kiosk_copy.dart';

void main() {
  String c(String code, {int status = 422, bool device = false}) => kioskCopy(
    ApiException(status, code: code),
    label: 'Mother',
    device: device,
  );

  test('student invalid credentials', () => expect(c('invalid_credentials'), 'Student ID or PIN is wrong.'));
  test('device invalid credentials, with or without code', () {
    const copy = "Email or password is wrong, or this account can't set up tablets.";
    expect(c('invalid_credentials', status: 401, device: true), copy);
    expect(kioskCopy(const ApiException(401), device: true), copy);
  });
  test('school_required', () => expect(c('school_required', device: true), 'Enter the school ID (super admin only).'));
  test('school_inactive', () => expect(c('school_inactive', device: true), 'This school is not active.'));
  test('outside_calling_hours', () => expect(c('outside_calling_hours'), 'You can call only during calling hours.'));
  test(
    'insufficient_balance',
    () => expect(c('insufficient_balance'), 'Not enough talk time. Ask your parent to recharge.'),
  );
  test('contact_no_app', () => expect(c('contact_no_app'), "Mother hasn't installed the app yet."));
  test('contact_busy', () => expect(c('contact_busy', status: 409), 'Mother is on another call. Try again soon.'));
  test('call_in_progress', () => expect(c('call_in_progress', status: 409), 'You already have a call going.'));
  test('contact_not_linked', () => expect(c('contact_not_linked'), "This contact isn't on your list."));
  test('student_inactive and school_not_on_app', () {
    expect(c('student_inactive'), "Calling isn't available right now. Ask your school office.");
    expect(c('school_not_on_app'), "Calling isn't available right now. Ask your school office.");
  });
  test('call_failed', () => expect(c('call_failed', status: 503), "The call couldn't connect. Try again."));
  test('fallbacks use errorCopy', () {
    expect(kioskCopy(const ApiException(0, network: true)), 'No internet connection.');
    expect(kioskCopy(const ApiException(429)), 'Too many attempts. Wait a minute and try again.');
    expect(kioskCopy(StateError('x')), 'Something went wrong. Please try again.');
  });

  test('outcome copy', () {
    expect(outcomeCopy('ended', label: 'Mother', billedSeconds: 125), 'Call ended · 2:05');
    expect(outcomeCopy('missed', label: 'Mother'), "Mother didn't answer.");
    expect(outcomeCopy('declined', label: 'Mother'), "Mother can't talk right now.");
    expect(outcomeCopy('ended_no_balance', label: 'Mother'), 'Talk time finished.');
    expect(outcomeCopy('failed', label: 'Mother'), "The call couldn't connect. Try again.");
    expect(outcomeCopy(null, label: 'Mother'), 'Call ended.');
    expect(outcomeCopy('answered', label: 'Mother'), 'Call ended.');
  });
}
