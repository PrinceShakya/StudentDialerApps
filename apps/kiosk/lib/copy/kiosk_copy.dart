import 'package:sd_core/sd_core.dart';

const _closed = "Calling isn't available right now. Ask your school office.";
const _failed = "The call couldn't connect. Try again.";

/// User-facing copy for an API error on the tablet (plan: Error and outcome copy).
/// [device] marks the Set-up screen, where 401 means the admin's credentials were refused.
String kioskCopy(Object error, {String? label, bool device = false}) {
  if (error is! ApiException) return errorCopy(error);
  final who = label ?? 'This contact';
  if (device && (error.status == 401 || error.code == 'invalid_credentials')) {
    return "Email or password is wrong, or this account can't set up tablets.";
  }
  return switch (error.code) {
    'invalid_credentials' => 'Student ID or PIN is wrong.',
    'school_required' => 'Enter the school ID (super admin only).',
    'school_inactive' => 'This school is not active.',
    'outside_calling_hours' => 'You can call only during calling hours.',
    'insufficient_balance' => 'Not enough talk time. Ask your parent to recharge.',
    'contact_no_app' => "$who hasn't installed the app yet.",
    'contact_busy' => '$who is on another call. Try again soon.',
    'call_in_progress' => 'You already have a call going.',
    'contact_not_linked' => "This contact isn't on your list.",
    'student_inactive' || 'school_not_on_app' => _closed,
    'call_failed' => _failed,
    _ => errorCopy(error),
  };
}

/// Copy for a finished call's final status; null when it couldn't be fetched.
String outcomeCopy(String? status, {required String label, int billedSeconds = 0}) => switch (status) {
      'ended' => 'Call ended · ${formatDuration(billedSeconds)}',
      'missed' => "$label didn't answer.",
      'declined' => "$label can't talk right now.",
      'ended_no_balance' => 'Talk time finished.',
      'failed' => _failed,
      _ => 'Call ended.',
    };
