import '../../domain/models/upload_draft.dart';
import '../../domain/models/upload_result.dart';
import '../models/upload_request_dto.dart';
import '../services/credentials_storage.dart';
import '../services/e621_api_service.dart';

/// Contract for submitting an upload draft to the imageboard.
abstract interface class UploadRepository {
  Future<UploadResult> submitUpload(
    UploadDraft draft, {
    void Function(double progress)? onProgress,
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

  @override
  Future<UploadResult> submitUpload(
    UploadDraft draft, {
    void Function(double progress)? onProgress,
  }) async {
    UploadRequestDto.fromDraft(draft).toFormFields();

    await Future<void>.delayed(simulatedDelay);

    const dummyPostId = 4829103;
    return UploadResult(
      postId: dummyPostId,
      postUrl: '$baseUrl/posts/$dummyPostId',
      isDummy: true,
    );
  }
}

/// Production repository backed by [E621ApiService] and [CredentialsStorage].
class RemoteUploadRepository implements UploadRepository {
  RemoteUploadRepository({
    required E621ApiService apiService,
    required CredentialsStorage credentialsStorage,
  }) : _apiService = apiService,
       _credentialsStorage = credentialsStorage;

  final E621ApiService _apiService;
  final CredentialsStorage _credentialsStorage;

  @override
  Future<UploadResult> submitUpload(
    UploadDraft draft, {
    void Function(double progress)? onProgress,
  }) async {
    final credentials = await _credentialsStorage.load();
    if (credentials == null || !credentials.isValid) {
      throw const E621ApiException(
        'No saved e621 credentials found. Please sign in again.',
      );
    }

    final request = UploadRequestDto.fromDraft(draft);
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
}
