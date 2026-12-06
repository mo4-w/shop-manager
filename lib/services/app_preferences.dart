import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  AppPreferences._();

  static const editDeleteKey = 'edit_delete_enabled';
  static const biometricLockKey = 'biometric_lock_enabled';

  static Future<bool> get editDeleteEnabled async =>
      (await SharedPreferences.getInstance()).getBool(editDeleteKey) ?? false;

  static Future<bool> get biometricLockEnabled async =>
      (await SharedPreferences.getInstance()).getBool(biometricLockKey) ?? false;
}
