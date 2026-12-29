import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:upload621/domain/models/e621_credentials.dart';
import 'package:upload621/domain/models/e621_pool.dart';
import 'package:upload621/domain/models/e621_user_profile.dart';
import 'package:upload621/domain/models/tag_search_result.dart';

import '../models/upload_request_dto.dart';
import 'credentials_storage.dart';

/// Exception thrown when an e621 API request fails.
class E621ApiException implements Exception {
  const E621ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      statusCode != null ? 'HTTP $statusCode: $message' : message;
}

/// Service for communicating with the e621 `/uploads.json` API.
class E621ApiService {
  E621ApiService({
    this.baseUrl = 'https://e621.net',
    this.userAgent = defaultUserAgent,
    http.Client? client,
    CredentialsStorage? credentialsStorage,
    this.profileRequestDelay = const Duration(milliseconds: 700),
  }) : _client = client ?? http.Client(),
       _credentialsStorage = credentialsStorage;

  static const String defaultUserAgent = 'Upload621 by radio_falcon';
  static const Duration _shortTimeout = Duration(seconds: 20);
  static const Duration _uploadTimeout = Duration(minutes: 5);

  final String baseUrl;
  final String userAgent;
  final http.Client _client;
  final CredentialsStorage? _credentialsStorage;
  final Duration profileRequestDelay;

  /// Verifies [credentials] against e621 using an authenticated endpoint.
  Future<void> verifyCredentials(E621Credentials credentials) async {
    final uri = Uri.parse('$baseUrl/favorites.json')
        .replace(queryParameters: const {'limit': '1'});
    final basicToken = base64Encode(
      utf8.encode('${credentials.username}:${credentials.apiKey}'),
    );
    final headers = <String, String>{
      'Authorization': 'Basic $basicToken',
      'User-Agent': userAgent,
      'Accept': 'application/json',
    };

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_shortTimeout);
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw E621ApiException(
          'Invalid username or API key (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw E621ApiException(
          'Verification failed with HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }
    } on E621ApiException {
      rethrow;
    } catch (error) {
      throw E621ApiException('Could not verify credentials: $error');
    }
  }

  /// Fetches the user profile for [credentials] via `GET /users.json`.
  ///
  /// Returns `null` if the profile cannot be fetched or no exact username match
  /// is found.
  Future<E621UserProfile?> fetchCurrentUserProfile(
    E621Credentials credentials,
  ) async {
    final trimmedUsername = credentials.username.trim();
    if (trimmedUsername.isEmpty) return null;

    final uri = Uri.parse('$baseUrl/users.json').replace(
      queryParameters: <String, String>{
        'search[name_matches]': trimmedUsername,
      },
    );
    final basicToken = base64Encode(
      utf8.encode('${credentials.username}:${credentials.apiKey}'),
    );
    final headers = <String, String>{
      'Authorization': 'Basic $basicToken',
      'User-Agent': userAgent,
      'Accept': 'application/json',
    };

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_shortTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      final List<dynamic>? rawUsers;
      if (decoded is List<dynamic>) {
        rawUsers = decoded;
      } else if (decoded is Map<String, dynamic> &&
          decoded['users'] is List<dynamic>) {
        rawUsers = decoded['users'] as List<dynamic>;
      } else {
        return null;
      }

      final lowerTarget = trimmedUsername.toLowerCase();
      for (final item in rawUsers) {
        if (item is Map<String, dynamic>) {
          final profile = E621UserProfile.fromJson(item);
          if (profile.id > 0 && profile.name.toLowerCase() == lowerTarget) {
            if (profile.canUploadFree) {
              return profile;
            }
            if (profileRequestDelay > Duration.zero) {
              await Future<void>.delayed(profileRequestDelay);
            }
            final limitInfo = await _fetchUploadLimit(profile.id, headers);
            return profile.copyWith(
              uploadLimit: limitInfo.uploadLimit,
              uploadSlots: limitInfo.uploadSlots,
            );
          }
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<({int? uploadLimit, int? uploadSlots})> _fetchUploadLimit(
    int userId,
    Map<String, String> headers,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/users/$userId/upload_limit.json');
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_shortTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return (uploadLimit: null, uploadSlots: null);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return (
          uploadLimit: (decoded['upload_limit'] as num?)?.toInt(),
          uploadSlots: (decoded['upload_slots'] as num?)?.toInt(),
        );
      }
    } catch (_) {}
    return (uploadLimit: null, uploadSlots: null);
  }

  /// Searches e621 tags via `GET /tags.json` matching [query] as a prefix.
  Future<List<TagSearchResult>> searchTags(
    String query, {
    List<int>? categories,
    int limit = 10,
    E621Credentials? credentials,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final queryParams = <String, String>{
      'search[name_matches]': '$trimmed*',
      'search[order]': 'count',
      'search[hide_empty]': 'true',
      'limit': limit.toString(),
      if (categories != null && categories.isNotEmpty)
        'search[category]': categories.join(','),
    };

    final uri = Uri.parse('$baseUrl/tags.json')
        .replace(queryParameters: queryParams);

    final headers = <String, String>{
      'User-Agent': userAgent,
      'Accept': 'application/json',
      if (credentials != null && credentials.isValid)
        'Authorization':
            'Basic ${base64Encode(utf8.encode('${credentials.username}:${credentials.apiKey}'))}',
    };

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_shortTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await _logError(
          message: 'Tag search failed with status ${response.statusCode}.',
          statusCode: response.statusCode,
          responseBody: response.body,
        );
        return const [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) return const [];

      return [
            for (final item in decoded)
              if (item is Map<String, dynamic>) TagSearchResult.fromJson(item),
          ]
          .where(
            (tag) =>
                categories == null ||
                categories.isEmpty ||
                categories.contains(tag.category),
          )
          .toList(growable: false);
    } catch (error, stackTrace) {
      await _logError(
        message: 'Tag search error: $error',
        stackTrace: stackTrace.toString(),
      );
      return const [];
    }
  }

  /// Sends a `POST /uploads.json` multipart request to e621.
  Future<UploadResponseDto> createUpload(
    UploadRequestDto request, {
    required E621Credentials credentials,
    void Function(int bytesSent, int totalBytes)? onProgress,
  }) async {
    final uri = Uri.parse('$baseUrl/uploads.json');
    final multipart = http.MultipartRequest('POST', uri);

    final basicToken = base64Encode(
      utf8.encode('${credentials.username}:${credentials.apiKey}'),
    );
    multipart.headers.addAll(<String, String>{
      'Authorization': 'Basic $basicToken',
      'User-Agent': userAgent,
      'Accept': 'application/json',
    });

    multipart.fields.addAll(request.toFormFields());

    if (request.fileBytes != null) {
      multipart.files.add(
        http.MultipartFile.fromBytes(
          'upload[file]',
          request.fileBytes!,
          filename: request.fileName ?? 'upload',
        ),
      );
    } else if (request.filePath != null && request.filePath!.isNotEmpty) {
      multipart.files.add(
        await http.MultipartFile.fromPath(
          'upload[file]',
          request.filePath!,
          filename: request.fileName,
        ),
      );
    }

    try {
      final http.StreamedResponse streamed;
      if (onProgress != null) {
        final totalBytes = multipart.contentLength;
        var bytesSent = 0;
        final byteStream = multipart.finalize();
        final streamedRequest = http.StreamedRequest('POST', uri)
          ..contentLength = totalBytes
          ..followRedirects = multipart.followRedirects
          ..maxRedirects = multipart.maxRedirects
          ..persistentConnection = multipart.persistentConnection;
        streamedRequest.headers.addAll(multipart.headers);

        byteStream.listen(
          (chunk) {
            bytesSent += chunk.length;
            streamedRequest.sink.add(chunk);
            onProgress(bytesSent, totalBytes);
          },
          onError: streamedRequest.sink.addError,
          onDone: streamedRequest.sink.close,
          cancelOnError: true,
        );
        streamed = await _client.send(streamedRequest).timeout(_uploadTimeout);
      } else {
        streamed = await _client.send(multipart).timeout(_uploadTimeout);
      }
      final response = await http.Response.fromStream(streamed)
          .timeout(_uploadTimeout);
      final body = response.body;

      Map<String, dynamic>? jsonBody;
      if (body.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(body);
          if (decoded is Map<String, dynamic>) {
            jsonBody = decoded;
          }
        } catch (_) {
          // Non-JSON error body (e.g. HTML gateway error) handled below.
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (jsonBody != null) {
          return UploadResponseDto.fromJson(jsonBody);
        }
        const message = 'Received empty or non-JSON success response.';
        await _logError(
          message: message,
          statusCode: response.statusCode,
          responseBody: body,
        );
        throw E621ApiException(message, statusCode: response.statusCode);
      }

      // HTTP 412 with reason == "duplicate" returns the existing post ID & location.
      if (response.statusCode == 412 &&
          jsonBody != null &&
          jsonBody['reason'] == 'duplicate') {
        return UploadResponseDto.fromJson(jsonBody);
      }

      final reason =
          jsonBody?['reason']?.toString() ??
          jsonBody?['message']?.toString() ??
          'Upload failed with status ${response.statusCode}.';
      await _logError(
        message: reason,
        statusCode: response.statusCode,
        responseBody: body,
      );
      throw E621ApiException(reason, statusCode: response.statusCode);
    } on E621ApiException {
      rethrow;
    } catch (error, stackTrace) {
      await _logError(
        message: error.toString(),
        stackTrace: stackTrace.toString(),
      );
      throw E621ApiException('Network or request error: $error');
    }
  }

  Map<String, String> _authHeaders(E621Credentials? credentials) {
    return <String, String>{
      'User-Agent': userAgent,
      'Accept': 'application/json',
      if (credentials != null && credentials.isValid)
        'Authorization':
            'Basic ${base64Encode(utf8.encode('${credentials.username}:${credentials.apiKey}'))}',
    };
  }

  /// Searches e621 pools via `GET /pools.json`.
  Future<List<E621Pool>> searchPools(
    String query, {
    int limit = 15,
    E621Credentials? credentials,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.parse('$baseUrl/pools.json').replace(
      queryParameters: <String, String>{
        'search[name_matches]': '*$trimmed*',
        'search[order]': 'updated_at',
        'limit': limit.toString(),
      },
    );

    try {
      final response = await _client
          .get(uri, headers: _authHeaders(credentials))
          .timeout(_shortTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await _logError(
          message: 'Pool search failed with status ${response.statusCode}.',
          statusCode: response.statusCode,
          responseBody: response.body,
        );
        throw E621ApiException(
          'Pool search failed with HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) return const [];

      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>) E621Pool.fromJson(item),
      ];
    } on E621ApiException {
      rethrow;
    } catch (error, stackTrace) {
      await _logError(
        message: 'Pool search error: $error',
        stackTrace: stackTrace.toString(),
      );
      throw E621ApiException('Could not search pools: $error');
    }
  }

  /// Fetches a single pool by [poolId] via `GET /pools/<poolId>.json`.
  Future<E621Pool> getPool(int poolId, {E621Credentials? credentials}) async {
    final uri = Uri.parse('$baseUrl/pools/$poolId.json');

    try {
      final response = await _client
          .get(uri, headers: _authHeaders(credentials))
          .timeout(_shortTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await _logError(
          message:
              'Get pool #$poolId failed with status ${response.statusCode}.',
          statusCode: response.statusCode,
          responseBody: response.body,
        );
        throw E621ApiException(
          response.statusCode == 404
              ? 'Pool #$poolId was not found.'
              : 'Failed to load pool #$poolId (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const E621ApiException('Received invalid pool JSON response.');
      }
      return E621Pool.fromJson(decoded);
    } on E621ApiException {
      rethrow;
    } catch (error, stackTrace) {
      await _logError(
        message: 'Get pool #$poolId error: $error',
        stackTrace: stackTrace.toString(),
      );
      throw E621ApiException('Could not load pool #$poolId: $error');
    }
  }

  /// Creates a new pool via `POST /pools.json`.
  Future<E621Pool> createPool({
    required String name,
    required String description,
    required PoolCategory category,
    required E621Credentials credentials,
  }) async {
    final uri = Uri.parse('$baseUrl/pools.json');
    final bodyFields = <String, String>{
      'pool[name]': name.trim(),
      'pool[description]': description,
      'pool[category]': category.apiValue,
    };

    try {
      final response = await _client
          .post(uri, headers: _authHeaders(credentials), body: bodyFields)
          .timeout(_shortTimeout);
      return await _parsePoolMutationResponse(
        response,
        failureAction: 'Create pool',
      );
    } on E621ApiException {
      rethrow;
    } catch (error, stackTrace) {
      await _logError(
        message: 'Create pool error: $error',
        stackTrace: stackTrace.toString(),
      );
      throw E621ApiException('Could not create pool: $error');
    }
  }

  /// Updates an existing pool via `PUT /pools/<poolId>.json`.
  Future<E621Pool> updatePool({
    required int poolId,
    List<int>? postIds,
    String? name,
    String? description,
    PoolCategory? category,
    bool? isActive,
    required E621Credentials credentials,
  }) async {
    final uri = Uri.parse('$baseUrl/pools/$poolId.json');
    final bodyFields = <String, String>{
      if (name != null) 'pool[name]': name.trim(),
      if (description != null) 'pool[description]': description,
      if (postIds != null) 'pool[post_ids]': postIds.join(' '),
      if (isActive != null) 'pool[is_active]': isActive ? '1' : '0',
      if (category != null) 'pool[category]': category.apiValue,
    };

    try {
      final response = await _client
          .put(uri, headers: _authHeaders(credentials), body: bodyFields)
          .timeout(_shortTimeout);
      return await _parsePoolMutationResponse(
        response,
        failureAction: 'Update pool #$poolId',
        emptySuccessFallback: () => E621Pool(
          id: poolId,
          name: name?.trim() ?? 'Pool #$poolId',
          description: description ?? '',
          category: category ?? PoolCategory.series,
          postIds: postIds ?? const [],
          postCount: postIds?.length,
        ),
      );
    } on E621ApiException {
      rethrow;
    } catch (error, stackTrace) {
      await _logError(
        message: 'Update pool #$poolId error: $error',
        stackTrace: stackTrace.toString(),
      );
      throw E621ApiException('Could not update pool #$poolId: $error');
    }
  }

  Future<E621Pool> _parsePoolMutationResponse(
    http.Response response, {
    required String failureAction,
    E621Pool Function()? emptySuccessFallback,
  }) async {
    Map<String, dynamic>? jsonBody;
    if (response.body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          jsonBody = decoded;
        }
      } catch (_) {}
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (jsonBody != null) {
        return E621Pool.fromJson(jsonBody);
      }
      if (emptySuccessFallback != null &&
          (response.statusCode == 204 || response.body.trim().isEmpty)) {
        return emptySuccessFallback();
      }
      const message = 'Received empty or non-JSON pool response.';
      await _logError(
        message: message,
        statusCode: response.statusCode,
        responseBody: response.body,
      );
      throw E621ApiException(message, statusCode: response.statusCode);
    }

    final reason =
        jsonBody?['reason']?.toString() ??
        jsonBody?['message']?.toString() ??
        '$failureAction failed with status ${response.statusCode}.';
    await _logError(
      message: reason,
      statusCode: response.statusCode,
      responseBody: response.body,
    );
    throw E621ApiException(reason, statusCode: response.statusCode);
  }

  Future<void> _logError({
    required String message,
    int? statusCode,
    String? responseBody,
    String? stackTrace,
  }) async {
    final storage = _credentialsStorage;
    if (storage == null) return;

    final truncatedBody = responseBody != null && responseBody.length > 2000
        ? '${responseBody.substring(0, 2000)}...(truncated)'
        : responseBody;

    await storage.appendErrorLog(
      UploadErrorLog(
        timestamp: DateTime.now().toUtc().toIso8601String(),
        message: message,
        statusCode: statusCode,
        responseBody: truncatedBody,
        stackTrace: stackTrace,
      ),
    );
  }
}
