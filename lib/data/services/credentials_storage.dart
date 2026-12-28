import 'package:upload621/domain/models/e621_credentials.dart';

import 'credentials_storage_stub.dart'
    if (dart.library.io) 'credentials_storage_io.dart' as impl;

/// Persists [E621Credentials] in `.upload621` inside the user's home directory
/// on native platforms, with an in-memory fallback on non-IO platforms (e.g. Web).
class CredentialsStorage {
  CredentialsStorage({String? homeDirectoryPath})
      : _delegate = impl.createCredentialsStorage(
          homeDirectoryPath: homeDirectoryPath,
        );

  static const String fileName = '.upload621';

  final CredentialsStorageBackend _delegate;

  Future<E621Credentials?> load() => _delegate.load();

  Future<void> save(E621Credentials credentials) =>
      _delegate.save(credentials);

  Future<void> clear() => _delegate.clear();
}

/// Platform backend interface for [CredentialsStorage].
abstract interface class CredentialsStorageBackend {
  Future<E621Credentials?> load();
  Future<void> save(E621Credentials credentials);
  Future<void> clear();
}
