import 'package:upload621/domain/models/e621_credentials.dart';

import 'credentials_storage_stub.dart'
    if (dart.library.io) 'credentials_storage_io.dart'
    as impl;

/// A single error log entry persisted in `.upload621` for debugging.
class UploadErrorLog {
  const UploadErrorLog({
    required this.timestamp,
    required this.message,
    this.statusCode,
    this.responseBody,
    this.stackTrace,
  });

  factory UploadErrorLog.fromJson(Map<String, dynamic> json) {
    return UploadErrorLog(
      timestamp: json['timestamp'] as String? ?? '',
      message: json['message'] as String? ?? '',
      statusCode: json['status_code'] as int?,
      responseBody: json['response_body'] as String?,
      stackTrace: json['stack_trace'] as String?,
    );
  }

  final String timestamp;
  final String message;
  final int? statusCode;
  final String? responseBody;
  final String? stackTrace;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'timestamp': timestamp,
      'message': message,
      if (statusCode != null) 'status_code': statusCode,
      if (responseBody != null) 'response_body': responseBody,
      if (stackTrace != null) 'stack_trace': stackTrace,
    };
  }
}

/// Persists [E621Credentials] and [UploadErrorLog] entries in `.upload621`
/// inside the user's home directory on native platforms, with an in-memory
/// fallback on non-IO platforms.
class CredentialsStorage {
  CredentialsStorage({String? homeDirectoryPath})
    : _delegate = impl.createCredentialsStorage(
        homeDirectoryPath: homeDirectoryPath,
      );

  static const String fileName = '.upload621';
  static const int maxErrorLogs = 50;

  final CredentialsStorageBackend _delegate;

  Future<E621Credentials?> load() => _delegate.load();

  Future<void> save(E621Credentials credentials) => _delegate.save(credentials);

  Future<void> clear() => _delegate.clear();

  Future<List<UploadErrorLog>> loadErrorLogs() => _delegate.loadErrorLogs();

  Future<void> appendErrorLog(UploadErrorLog entry) =>
      _delegate.appendErrorLog(entry);

  Future<void> clearErrorLogs() => _delegate.clearErrorLogs();
}

/// Platform backend interface for [CredentialsStorage].
abstract interface class CredentialsStorageBackend {
  Future<E621Credentials?> load();
  Future<void> save(E621Credentials credentials);
  Future<void> clear();
  Future<List<UploadErrorLog>> loadErrorLogs();
  Future<void> appendErrorLog(UploadErrorLog entry);
  Future<void> clearErrorLogs();
}
