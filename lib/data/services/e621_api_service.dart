import '../models/upload_request_dto.dart';

/// Backend service stub for communicating with the e621 API.
///
/// TODO(api): Implement real HTTP multipart/form-data requests with a
/// descriptive `User-Agent` header and Basic Auth (`username:api_key`)
/// against `https://e621.net/uploads.json`.
class E621ApiService {
  E621ApiService({
    this.baseUrl = 'https://e621.net',
    this.userAgent = defaultUserAgent,
  });

  static const String defaultUserAgent = 'Upload621 by radio_falcon';

  final String baseUrl;
  final String userAgent;

  /// Sends an upload request to the remote e621 API.
  ///
  /// Currently unimplemented; swap in an HTTP client (e.g. `package:http`
  /// or `dio`) when wiring up the real backend.
  Future<UploadResponseDto> createUpload(UploadRequestDto request) {
    throw UnimplementedError(
      'E621ApiService.createUpload is not wired up yet. '
      'Use DummyUploadRepository while tweaking the UI.',
    );
  }
}
