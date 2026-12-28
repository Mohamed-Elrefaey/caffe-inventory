/// AuthService — manages the admin password stored in a local file.
/// Password is stored as plain text (local desktop app, not a web service).
/// Default password: 000000
library;

import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

const _defaultPassword = '000000';
const _fileName = 'admin_pass.dat';

class AuthService {
  // ── File helpers ──────────────────────────────────────────────────────────

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// Returns the current password (default if file doesn't exist).
  Future<String> getPassword() async {
    final f = await _file();
    if (!f.existsSync()) return _defaultPassword;
    final content = f.readAsStringSync().trim();
    return content.isEmpty ? _defaultPassword : content;
  }

  /// Returns true if [input] matches the stored password.
  Future<bool> verify(String input) async {
    final stored = await getPassword();
    return input == stored;
  }

  /// Saves a new password. Throws if [newPassword] is empty.
  Future<void> changePassword(String newPassword) async {
    if (newPassword.trim().isEmpty) {
      throw Exception('كلمة المرور لا يمكن أن تكون فارغة');
    }
    final f = await _file();
    await f.writeAsString(newPassword.trim());
  }

  /// Resets back to the default password.
  Future<void> resetToDefault() async {
    final f = await _file();
    if (f.existsSync()) await f.delete();
  }
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
