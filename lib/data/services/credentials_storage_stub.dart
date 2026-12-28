import 'package:upload621/domain/models/e621_credentials.dart';

import 'credentials_storage.dart';

CredentialsStorageBackend createCredentialsStorage({
  String? homeDirectoryPath,
}) => MemoryCredentialsStorage();

/// In-memory fallback for non-IO platforms such as Flutter Web.
class MemoryCredentialsStorage implements CredentialsStorageBackend {
  E621Credentials? _cached;
  final List<UploadErrorLog> _logs = [];

  @override
  Future<E621Credentials?> load() async => _cached;

  @override
  Future<void> save(E621Credentials credentials) async {
    _cached = credentials;
  }

  @override
  Future<void> clear() async {
    _cached = null;
  }

  @override
  Future<List<UploadErrorLog>> loadErrorLogs() async =>
      List<UploadErrorLog>.unmodifiable(_logs);

  @override
  Future<void> appendErrorLog(UploadErrorLog entry) async {
    _logs.add(entry);
    if (_logs.length > CredentialsStorage.maxErrorLogs) {
      _logs.removeRange(0, _logs.length - CredentialsStorage.maxErrorLogs);
    }
  }

  @override
  Future<void> clearErrorLogs() async {
    _logs.clear();
  }
}
