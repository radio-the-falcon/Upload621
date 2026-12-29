import 'dart:async';

import 'package:flutter/material.dart';

import 'package:upload621/data/services/credentials_storage.dart';
import 'package:upload621/domain/models/e621_credentials.dart';
import 'package:upload621/domain/models/e621_user_profile.dart';

/// Manages loading, saving, and clearing the user's e621 API credentials.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required CredentialsStorage storage,
    E621Credentials? initialCredentials,
    E621UserProfile? initialUserProfile,
    Future<void> Function(E621Credentials credentials)? verifyCredentials,
    Future<E621UserProfile?> Function(E621Credentials credentials)?
    fetchUserProfile,
    Duration profileRefreshInterval = const Duration(minutes: 1),
  }) : _storage = storage,
       _verifyCredentials = verifyCredentials,
       _fetchUserProfile = fetchUserProfile,
       _profileRefreshInterval = profileRefreshInterval,
       _credentials = initialCredentials,
       _userProfile = initialUserProfile,
       _isLoading = initialCredentials == null {
    if (_credentials != null && _fetchUserProfile != null) {
      _startProfileRefreshTimer();
    }
  }

  final CredentialsStorage _storage;
  final Future<void> Function(E621Credentials credentials)? _verifyCredentials;
  final Future<E621UserProfile?> Function(E621Credentials credentials)?
  _fetchUserProfile;
  final Duration _profileRefreshInterval;

  Timer? _profileRefreshTimer;
  bool _isRefreshingProfile = false;

  E621Credentials? _credentials;
  E621Credentials? get credentials => _credentials;

  E621UserProfile? _userProfile;
  E621UserProfile? get userProfile => _userProfile;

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
      if (_credentials != null) {
        unawaited(refreshUserProfile());
        _startProfileRefreshTimer();
      }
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
      _userProfile = null;
      unawaited(refreshUserProfile());
      _startProfileRefreshTimer();
      return true;
    } catch (error) {
      _errorMessage = error.toString();
      return false;
    } finally {
      _isVerifying = false;
      notifyListeners();
    }
  }

  void _startProfileRefreshTimer() {
    _stopProfileRefreshTimer();
    if (_fetchUserProfile == null || _profileRefreshInterval <= Duration.zero) {
      return;
    }
    _profileRefreshTimer = Timer.periodic(_profileRefreshInterval, (_) {
      unawaited(refreshUserProfile());
    });
  }

  void _stopProfileRefreshTimer() {
    _profileRefreshTimer?.cancel();
    _profileRefreshTimer = null;
  }

  /// Refreshes the signed-in user's profile (ID, upload limit, upload count).
  Future<void> refreshUserProfile() async {
    final creds = _credentials;
    final fetcher = _fetchUserProfile;
    if (creds == null || fetcher == null || _isRefreshingProfile) return;
    _isRefreshingProfile = true;
    try {
      final profile = await fetcher(creds);
      if (_credentials?.username == creds.username && profile != null) {
        _userProfile = profile;
        notifyListeners();
      }
    } finally {
      _isRefreshingProfile = false;
    }
  }

  Future<List<UploadErrorLog>> loadErrorLogs() => _storage.loadErrorLogs();

  Future<void> clearErrorLogs() => _storage.clearErrorLogs();

  Future<void> logout() async {
    _stopProfileRefreshTimer();
    await _storage.clear();
    _credentials = null;
    _userProfile = null;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopProfileRefreshTimer();
    super.dispose();
  }
}
