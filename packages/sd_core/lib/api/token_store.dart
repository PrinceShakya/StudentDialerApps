import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<String?> readPhone();
  Future<void> writePhone(String phone);

  /// Wipes token and phone.
  Future<void> clear();
}

/// Keychain items stay readable after the first unlock since boot, so calls answered
/// on a locked iPhone can still authenticate. The token is cached after the first read.
class SecureTokenStore implements TokenStore {
  SecureTokenStore({
    this.key = 'sd_token',
    this.phoneKey = 'sd_phone',
    FlutterSecureStorage storage = const FlutterSecureStorage(
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
    ),
  }) : _s = storage;
  final String key;
  final String phoneKey;
  final FlutterSecureStorage _s;
  String? _token;

  @override
  Future<String?> read() async => _token ??= await _s.read(key: key);
  @override
  Future<void> write(String token) async {
    _token = token;
    await _s.write(key: key, value: token);
  }
  @override
  Future<String?> readPhone() => _s.read(key: phoneKey);
  @override
  Future<void> writePhone(String phone) => _s.write(key: phoneKey, value: phone);
  @override
  Future<void> clear() async {
    _token = null;
    await _s.delete(key: key);
    await _s.delete(key: phoneKey);
  }
}

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token]);
  String? _token;
  String? _phone;

  @override
  Future<String?> read() async => _token;
  @override
  Future<void> write(String token) async => _token = token;
  @override
  Future<String?> readPhone() async => _phone;
  @override
  Future<void> writePhone(String phone) async => _phone = phone;
  @override
  Future<void> clear() async => _token = _phone = null;
}
