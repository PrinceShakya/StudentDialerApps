import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('secure store uses the given keys', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const storage = FlutterSecureStorage();
    final s = SecureTokenStore(key: 'sd_device_token', phoneKey: 'sd_device_school', storage: storage);
    await s.write('t1');
    await s.writePhone('Saraswati');
    expect(await storage.readAll(), {'sd_device_token': 't1', 'sd_device_school': 'Saraswati'});
    await s.clear();
    expect(await storage.readAll(), isEmpty);
  });

  test('secure store defaults keep the parent keys', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const storage = FlutterSecureStorage();
    final s = SecureTokenStore(storage: storage);
    await s.write('t');
    await s.writePhone('98');
    expect(await storage.readAll(), {'sd_token': 't', 'sd_phone': '98'});
  });
}
