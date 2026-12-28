import '../../domain/models/upload_draft.dart';
import '../../domain/models/upload_result.dart';
import '../models/upload_request_dto.dart';
import '../services/e621_api_service.dart';

/// Contract for submitting an upload draft to the imageboard.
abstract interface class UploadRepository {
  Future<UploadResult> submitUpload(UploadDraft draft);
}

/// Dummy repository used during UI development.
///
/// Simulates network latency and returns a placeholder e621 post link without
/// making any real API requests.
class DummyUploadRepository implements UploadRepository {
  DummyUploadRepository({
    this.simulatedDelay = const Duration(milliseconds: 1100),
    this.baseUrl = 'https://e621.net',
  });

  final Duration simulatedDelay;
  final String baseUrl;

  @override
  Future<UploadResult> submitUpload(UploadDraft draft) async {
    // Build the DTO so any mapping issues surface early during UI testing.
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

/// Future production repository backed by [E621ApiService].
class RemoteUploadRepository implements UploadRepository {
  RemoteUploadRepository({required E621ApiService apiService})
      : _apiService = apiService;

  final E621ApiService _apiService;

  @override
  Future<UploadResult> submitUpload(UploadDraft draft) async {
    final request = UploadRequestDto.fromDraft(draft);
    final response = await _apiService.createUpload(request);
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
