import 'dart:convert';
import 'dart:io';

import 'package:upload621/domain/models/e621_credentials.dart';

import 'credentials_storage.dart';

CredentialsStorageBackend createCredentialsStorage({
  String? homeDirectoryPath,
}) => IoCredentialsStorage(homeDirectoryPath: homeDirectoryPath);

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

  Directory? _resolveRootDirectory() {
    final home = resolveHomeDirectory();
    if (home == null || home.isEmpty) return null;
    return Directory(
      '$home${Platform.pathSeparator}${CredentialsStorage.fileName}',
    );
  }

  /// Ensures `~/.upload621` exists as a directory, migrating any legacy
  /// single-file `~/.upload621` into `~/.upload621/credentials.json`.
  Future<Directory?> ensureRootDirectory() async {
    final rootDir = _resolveRootDirectory();
    if (rootDir == null) return null;

    final legacyFile = File(rootDir.path);
    if (await legacyFile.exists()) {
      String legacyContent = '';
      try {
        legacyContent = await legacyFile.readAsString();
      } catch (_) {}
      await legacyFile.delete();
      await rootDir.create(recursive: true);
      if (legacyContent.trim().isNotEmpty) {
        final target = File(
          '${rootDir.path}${Platform.pathSeparator}credentials.json',
        );
        await target.writeAsString(legacyContent);
      }
      return rootDir;
    }

    return rootDir;
  }

  Future<File?> _resolveFile({bool createDir = false}) async {
    final rootDir = await ensureRootDirectory();
    if (rootDir == null) return null;
    if (createDir) {
      await rootDir.create(recursive: true);
    }
    return File('${rootDir.path}${Platform.pathSeparator}credentials.json');
  }

  Future<Map<String, dynamic>> _readRawMap(File file) async {
    if (!await file.exists()) return <String, dynamic>{};
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic>
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<void> _writeRawMap(File file, Map<String, dynamic> data) async {
    await file.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(data));
  }

  @override
  Future<E621Credentials?> load() async {
    final file = await _resolveFile();
    if (file == null) return null;

    final data = await _readRawMap(file);
    final creds = E621Credentials.fromJson(data);
    return creds.isValid ? creds : null;
  }

  @override
  Future<void> save(E621Credentials credentials) async {
    final file = await _resolveFile(createDir: true);
    if (file == null) {
      throw StateError('Could not determine user home directory.');
    }

    final data = await _readRawMap(file);
    data['username'] = credentials.username;
    data['api_key'] = credentials.apiKey;
    await _writeRawMap(file, data);
  }

  @override
  Future<void> clear() async {
    final file = await _resolveFile();
    if (file == null || !await file.exists()) return;

    final data = await _readRawMap(file);
    data.remove('username');
    data.remove('api_key');

    if (data.isEmpty) {
      await file.delete();
    } else {
      await _writeRawMap(file, data);
    }
  }

  @override
  Future<List<UploadErrorLog>> loadErrorLogs() async {
    final file = await _resolveFile();
    if (file == null) return const [];

    final data = await _readRawMap(file);
    final rawLogs = data['error_logs'];
    if (rawLogs is! List) return const [];

    return [
      for (final item in rawLogs)
        if (item is Map<String, dynamic>) UploadErrorLog.fromJson(item),
    ];
  }

  @override
  Future<void> appendErrorLog(UploadErrorLog entry) async {
    final file = await _resolveFile(createDir: true);
    if (file == null) return;

    final data = await _readRawMap(file);
    final existing = data['error_logs'];
    final logs = existing is List ? List<dynamic>.from(existing) : <dynamic>[];
    logs.add(entry.toJson());
    if (logs.length > CredentialsStorage.maxErrorLogs) {
      logs.removeRange(0, logs.length - CredentialsStorage.maxErrorLogs);
    }
    data['error_logs'] = logs;
    await _writeRawMap(file, data);
  }

  @override
  Future<void> clearErrorLogs() async {
    final file = await _resolveFile();
    if (file == null || !await file.exists()) return;

    final data = await _readRawMap(file);
    if (!data.containsKey('error_logs')) return;
    data.remove('error_logs');

    if (data.isEmpty) {
      await file.delete();
    } else {
      await _writeRawMap(file, data);
    }
  }
}
