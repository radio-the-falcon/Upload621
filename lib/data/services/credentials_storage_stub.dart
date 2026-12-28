import 'package:upload621/domain/models/e621_credentials.dart';
import 'credentials_storage.dart';

CredentialsStorageBackend createCredentialsStorage({
  String? homeDirectoryPath,
}) =>
    MemoryCredentialsStorage();

/// In-memory fallback for non-IO platforms such as Flutter Web.
class MemoryCredentialsStorage implements CredentialsStorageBackend {
  E621Credentials? _cached;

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
}
