/// Discord-style handle: starts with @ followed by lowercase letters, numbers, underscore.
class UsernameConstants {
  UsernameConstants._();

  static final RegExp pattern = RegExp(r'^@[a-z0-9_]{3,32}$');

  static String? validate(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return 'Masukkan ID pengguna';
    }
    final value = raw.trim().toLowerCase();
    if (!value.startsWith('@')) {
      return 'Username harus diawali dengan @';
    }
    if (value.length < 4) { // @ + 3 chars
      return 'Minimal 3 karakter (setelah @)';
    }
    if (value.length > 33) { // @ + 32 chars
      return 'Maksimal 32 karakter (setelah @)';
    }
    if (!pattern.hasMatch(value)) {
      return 'Hanya huruf kecil, angka, dan underscore (_) setelah @';
    }
    return null;
  }

  static String normalize(String raw) {
    var value = raw.trim().toLowerCase();
    if (value.isNotEmpty && !value.startsWith('@')) {
      value = '@$value';
    }
    return value;
  }
}
