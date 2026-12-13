import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Windows implementation of [FlutterSecureStoragePlatform].
///
/// Implementasi resmi (`flutter_secure_storage_windows`) membutuhkan komponen
/// "C++ ATL" pada Visual Studio. Supaya aplikasi tetap bisa di-build/diuji di
/// desktop tanpa komponen tersebut, nilai disimpan lewat `shared_preferences`
/// dengan prefix khusus.
///
/// Catatan: di Android/iOS secure storage tetap memakai Keystore/Keychain asli;
/// kelas ini hanya terdaftar untuk platform Windows.
class FlutterSecureStorageWindows extends FlutterSecureStoragePlatform {
  /// Dipanggil otomatis oleh generated plugin registrant Flutter.
  static void registerWith() {
    FlutterSecureStoragePlatform.instance = FlutterSecureStorageWindows();
  }

  static const _prefix = 'flutter_secure_storage.';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async {
    final prefs = await _prefs;
    await prefs.setString('$_prefix$key', value);
  }

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async {
    final prefs = await _prefs;
    return prefs.getString('$_prefix$key');
  }

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async {
    final prefs = await _prefs;
    return prefs.containsKey('$_prefix$key');
  }

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async {
    final prefs = await _prefs;
    await prefs.remove('$_prefix$key');
  }

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) async {
    final prefs = await _prefs;
    final values = <String, String>{};
    for (final storedKey in prefs.getKeys()) {
      if (!storedKey.startsWith(_prefix)) continue;
      final value = prefs.getString(storedKey);
      if (value != null) {
        values[storedKey.substring(_prefix.length)] = value;
      }
    }
    return values;
  }

  @override
  Future<void> deleteAll({required Map<String, String> options}) async {
    final prefs = await _prefs;
    final keys = prefs.getKeys().where((k) => k.startsWith(_prefix)).toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
  }
}
