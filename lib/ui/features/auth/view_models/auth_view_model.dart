import 'package:flutter/material.dart';

import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/domain/models/e621_credentials.dart';

/// Manages loading, saving, and clearing the user's e621 API credentials.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required CredentialsStorage storage,
    E621Credentials? initialCredentials,
  })  : _storage = storage,
        _credentials = initialCredentials,
        _isLoading = initialCredentials == null;

  final CredentialsStorage _storage;

  E621Credentials? _credentials;
  E621Credentials? get credentials => _credentials;

  bool _isLoading;
  bool get isLoading => _isLoading;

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
    final creds = E621Credentials(
      username: trimmedUser,
      apiKey: trimmedKey,
    );

    try {
      await _storage.save(creds);
      _credentials = creds;
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = 'Failed to save credentials: $error';
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _storage.clear();
    _credentials = null;
    _errorMessage = null;
    notifyListeners();
  }
}
