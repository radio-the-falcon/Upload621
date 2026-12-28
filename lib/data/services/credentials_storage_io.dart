import 'dart:convert';
import 'dart:io';

import 'package:upload621/domain/models/e621_credentials.dart';
import 'credentials_storage.dart';

CredentialsStorageBackend createCredentialsStorage({
  String? homeDirectoryPath,
}) =>
    IoCredentialsStorage(homeDirectoryPath: homeDirectoryPath);

/// Native implementation storing `.upload621` in the user's home directory.
class IoCredentialsStorage implements CredentialsStorageBackend {
  IoCredentialsStorage({String? homeDirectoryPath})
      : _homeDirectoryPath = homeDirectoryPath;

  final String? _homeDirectoryPath;

  String? resolveHomeDirectory() {
    if (_homeDirectoryPath != null && _homeDirectoryPath.isNotEmpty) {
      return _homeDirectoryPath;
    }
    final env = Platform.environment;
    if (Platform.isWindows) {
      return env['USERPROFILE'] ?? env['HOME'];
    }
    return env['HOME'] ?? env['USERPROFILE'];
  }

  File? _resolveFile() {
    final home = resolveHomeDirectory();
    if (home == null || home.isEmpty) return null;
    return File('$home${Platform.pathSeparator}${CredentialsStorage.fileName}');
  }

  @override
  Future<E621Credentials?> load() async {
    final file = _resolveFile();
    if (file == null || !await file.exists()) return null;

    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final creds = E621Credentials.fromJson(decoded);
      return creds.isValid ? creds : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(E621Credentials credentials) async {
    final file = _resolveFile();
    if (file == null) {
      throw StateError('Could not determine user home directory.');
    }

    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(credentials.toJson()));
  }

  @override
  Future<void> clear() async {
    final file = _resolveFile();
    if (file != null && await file.exists()) {
      await file.delete();
    }
  }
}
