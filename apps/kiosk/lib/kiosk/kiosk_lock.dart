import 'package:flutter/services.dart';

/// Android lock task (kiosk) mode, available when the app is the tablet's Device Owner.
abstract final class KioskLock {
  static const _channel = MethodChannel('sd/kiosk');

  /// Pins the app to the screen. False when this tablet isn't provisioned for it.
  static Future<bool> enable() async {
    try {
      return await _channel.invokeMethod<bool>('enable') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
