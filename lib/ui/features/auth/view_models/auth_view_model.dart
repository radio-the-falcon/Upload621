import 'package:flutter/material.dart';

import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/domain/models/e621_credentials.dart';

/// Manages loading, saving, and clearing the user's e621 API credentials.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required CredentialsStorage storage,
    E621Credentials? initialCredentials,
    Future<void> Function(E621Credentials credentials)? verifyCredentials,
  }) : _storage = storage,
       _verifyCredentials = verifyCredentials,
       _credentials = initialCredentials,
       _isLoading = initialCredentials == null;

  final CredentialsStorage _storage;
  final Future<void> Function(E621Credentials credentials)? _verifyCredentials;

  E621Credentials? _credentials;
  E621Credentials? get credentials => _credentials;

  bool _isLoading;
  bool get isLoading => _isLoading;

  bool _isVerifying = false;
  bool get isVerifying => _isVerifying;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool get isAuthenticated => _credentials != null;

  Future<void> loadCredentials() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _credentials = await _storage.load();
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveCredentials({
    required String username,
    required String apiKey,
  }) async {
    final trimmedUser = username.trim();
    final trimmedKey = apiKey.trim();
    if (trimmedUser.isEmpty || trimmedKey.isEmpty) {
      _errorMessage = 'Please enter both your username and API key.';
      notifyListeners();
      return false;
    }

    _errorMessage = null;
    final creds = E621Credentials(username: trimmedUser, apiKey: trimmedKey);

    _isVerifying = true;
    notifyListeners();

    try {
      if (_verifyCredentials != null) {
        await _verifyCredentials(creds);
      }
      await _storage.save(creds);
      _credentials = creds;
      return true;
    } catch (error) {
      _errorMessage = error.toString();
      return false;
    } finally {
      _isVerifying = false;
      notifyListeners();
    }
  }

  Future<List<UploadErrorLog>> loadErrorLogs() => _storage.loadErrorLogs();

  Future<void> clearErrorLogs() => _storage.clearErrorLogs();

  Future<void> logout() async {
    await _storage.clear();
    _credentials = null;
    _errorMessage = null;
    notifyListeners();
  }
}
