import '../../domain/models/e621_credentials.dart';
import '../../domain/models/e621_pool.dart';
import '../../domain/models/upload_draft.dart';
import '../../domain/models/upload_result.dart';
import '../models/upload_request_dto.dart';
import '../services/credentials_storage.dart';
import '../services/e621_api_service.dart';

/// Contract for submitting uploads and managing pools on the imageboard.
abstract interface class UploadRepository {
  Future<UploadResult> submitUpload(
    UploadDraft draft, {
    void Function(double progress)? onProgress,
  });

  Future<List<E621Pool>> searchPools(String query);

  Future<E621Pool> getPool(int poolId);

  Future<E621Pool> createPool({
    required String name,
    required String description,
    required PoolCategory category,
  });

  Future<E621Pool> updatePool({
    required int poolId,
    List<int>? postIds,
    String? name,
    String? description,
    PoolCategory? category,
  });
}

/// Dummy repository used in widget tests without hitting the live network.
class DummyUploadRepository implements UploadRepository {
  DummyUploadRepository({
    this.simulatedDelay = const Duration(milliseconds: 1100),
    this.baseUrl = 'https://e621.net',
  });

  final Duration simulatedDelay;
  final String baseUrl;
  int _nextDummyPostId = 4829103;
  int _nextDummyPoolId = 1001;

  @override
  Future<UploadResult> submitUpload(
    UploadDraft draft, {
    void Function(double progress)? onProgress,
  }) async {
    UploadRequestDto.fromDraft(draft).toFormFields();

    await Future<void>.delayed(simulatedDelay);

    final dummyPostId = _nextDummyPostId++;
    return UploadResult(
      postId: dummyPostId,
      postUrl: '$baseUrl/posts/$dummyPostId',
      isDummy: true,
    );
  }

  @override
  Future<List<E621Pool>> searchPools(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return [
      E621Pool(
        id: 1000,
        name: query.trim().replaceAll(' ', '_'),
        description: 'Dummy matching pool',
        category: PoolCategory.series,
        postIds: const [101, 102],
        postCount: 2,
      ),
    ];
  }

  @override
  Future<E621Pool> getPool(int poolId) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return E621Pool(
      id: poolId,
      name: 'dummy_pool_$poolId',
      description: 'Dummy pool',
      category: PoolCategory.series,
      postIds: const [101, 102],
      postCount: 2,
    );
  }

  @override
  Future<E621Pool> createPool({
    required String name,
    required String description,
    required PoolCategory category,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return E621Pool(
      id: _nextDummyPoolId++,
      name: name.trim(),
      description: description,
      category: category,
      postIds: const [],
      postCount: 0,
    );
  }

  @override
  Future<E621Pool> updatePool({
    required int poolId,
    List<int>? postIds,
    String? name,
    String? description,
    PoolCategory? category,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final ids = postIds ?? const [];
    return E621Pool(
      id: poolId,
      name: name ?? 'dummy_pool_$poolId',
      description: description ?? '',
      category: category ?? PoolCategory.series,
      postIds: ids,
      postCount: ids.length,
    );
  }
}

/// Production repository backed by [E621ApiService] and [CredentialsStorage].
class RemoteUploadRepository implements UploadRepository {
  RemoteUploadRepository({
    required E621ApiService apiService,
    required CredentialsStorage credentialsStorage,
    bool Function()? isUploadFree,
  }) : _apiService = apiService,
       _credentialsStorage = credentialsStorage,
       _isUploadFree = isUploadFree;

  final E621ApiService _apiService;
  final CredentialsStorage _credentialsStorage;
  final bool Function()? _isUploadFree;

  Future<E621Credentials> _requireCredentials() async {
    final credentials = await _credentialsStorage.load();
    if (credentials == null || !credentials.isValid) {
      throw const E621ApiException(
        'No saved e621 credentials found. Please sign in again.',
      );
    }
    return credentials;
  }

  @override
  Future<UploadResult> submitUpload(
    UploadDraft draft, {
    void Function(double progress)? onProgress,
  }) async {
    final credentials = await _requireCredentials();

    final request = UploadRequestDto.fromDraft(
      draft,
      asPending: !(_isUploadFree?.call() ?? false),
    );
    final response = await _apiService.createUpload(
      request,
      credentials: credentials,
      onProgress: onProgress == null
          ? null
          : (sent, total) {
              if (total > 0) {
                onProgress((sent / total).clamp(0.0, 1.0));
              }
            },
    );
    final postUrl = response.location != null && response.location!.isNotEmpty
        ? '${_apiService.baseUrl}${response.location}'
        : '${_apiService.baseUrl}/posts/${response.postId}';

    return UploadResult(
      postId: response.postId,
      postUrl: postUrl,
      isDuplicate: response.isDuplicate,
    );
  }

  @override
  Future<List<E621Pool>> searchPools(String query) async {
    final credentials = await _credentialsStorage.load();
    return _apiService.searchPools(query, credentials: credentials);
  }

  @override
  Future<E621Pool> getPool(int poolId) async {
    final credentials = await _credentialsStorage.load();
    return _apiService.getPool(poolId, credentials: credentials);
  }

  @override
  Future<E621Pool> createPool({
    required String name,
    required String description,
    required PoolCategory category,
  }) async {
    final credentials = await _requireCredentials();
    return _apiService.createPool(
      name: name,
      description: description,
      category: category,
      credentials: credentials,
    );
  }

  @override
  Future<E621Pool> updatePool({
    required int poolId,
    List<int>? postIds,
    String? name,
    String? description,
    PoolCategory? category,
  }) async {
    final credentials = await _requireCredentials();
    return _apiService.updatePool(
      poolId: poolId,
      postIds: postIds,
      name: name,
      description: description,
      category: category,
      credentials: credentials,
    );
  }
}
