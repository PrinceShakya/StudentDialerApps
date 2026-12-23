import 'package:sd_core/sd_core.dart';

import '../models/child.dart';
import '../models/contact_number.dart';
import '../models/join_info.dart';
import '../models/refill.dart';

/// Typed calls to the parent endpoints in ipbx-admin-portal routes/api_mobile.php.
class ParentApi {
  ParentApi(this.api);
  final ApiClient api;

  static const _p = 'mobile/parent';

  Future<void> requestOtp(String phone) => api.post('$_p/otp', body: {'phone': phone});

  Future<String> verifyOtp(String phone, String otp) async =>
      (await api.post('$_p/otp/verify', body: {'phone': phone, 'otp': otp}))['parent_token'] as String;

  Future<void> registerPush({required String platform, String? fcmToken, String? voipToken}) =>
      api.post('$_p/push-token', body: {
        'platform': platform,
        'fcm_token': ?fcmToken,
        'voip_token': ?voipToken,
      });

  Future<void> logout() => api.post('$_p/logout');

  Future<void> deleteAccount() => api.delete('$_p/account');

  Future<List<Child>> children() async => [
        for (final c in (await api.get('$_p/children'))['children'] as List) Child.fromJson(c as Map<String, dynamic>)
      ];

  Future<CallPage> calls({int? studentId, int page = 1}) async => CallPage.fromJson(await api.get('$_p/calls', query: {
        if (studentId != null) 'student_id': '$studentId',
        'page': '$page',
      }));

  Future<NumbersView> numbers(int childId) async => NumbersView.fromJson(await api.get('$_p/children/$childId/numbers'));

  Future<void> sendNumberOtp(int childId, String phone) =>
      api.post('$_p/children/$childId/numbers/otp', body: {'phone': phone});

  Future<void> saveNumber(int childId, int order, {required String label, required String phone, String? otp}) =>
      api.put('$_p/children/$childId/numbers/$order', body: {'label': label, 'phone': phone, 'otp': ?otp});

  Future<void> removeNumber(int childId, int order) => api.delete('$_p/children/$childId/numbers/$order');

  Future<RefillStart> startRefill(int childId, double amount) async =>
      RefillStart.fromJson(await api.post('$_p/children/$childId/refill', body: {'amount': amount}));

  Future<RefillStatus> refillStatus(int orderId) async =>
      RefillStatus.fromJson(await api.get('$_p/refill-orders/$orderId'));

  Future<JoinInfo> acceptCall(int callId) async => JoinInfo.fromJson(await api.post('mobile/calls/$callId/accept'));

  Future<void> declineCall(int callId) => api.post('mobile/calls/$callId/decline');

  Future<void> hangupCall(int callId) => api.post('mobile/calls/$callId/hangup');
}
