import 'package:shared_preferences/shared_preferences.dart';

/// Simple key -> text storage on the device (like localStorage in the HTML).
///
/// The repository only knows this small interface, so:
///  - the app uses [SharedPrefsStorage] (real device storage)
///  - tests use [MemoryStorage] (no plugin needed, starts empty)
abstract class HrStorage {
  String? read(String key);
  Future<void> write(String key, String? value); // null -> delete the key
}

class SharedPrefsStorage implements HrStorage {
  final SharedPreferences _prefs;

  SharedPrefsStorage(this._prefs);

  /// Call once in main() before runApp.
  static Future<SharedPrefsStorage> open() async =>
      SharedPrefsStorage(await SharedPreferences.getInstance());

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setString(key, value);
    }
  }
}

/// In-memory storage for tests ("restart" = new repository, same storage).
class MemoryStorage implements HrStorage {
  final Map<String, String> values = {};

  @override
  String? read(String key) => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}
