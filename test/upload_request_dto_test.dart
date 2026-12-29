import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/data/models/upload_request_dto.dart';
import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/domain/models/upload_draft.dart';

void main() {
  group('UploadRequestDto', () {
    test('always includes upload[source] (even blank) and upload[as_pending] = true', () {
      const draft = UploadDraft(
        sourceType: MediaSourceType.remoteUrl,
        mediaUrl: 'https://d.furaffinity.net/art/wolf.png',
        rating: PostRating.questionable,
        noAvailableSource: true,
        generalTags: ['solo', 'wolf'],
      );

      final fields = UploadRequestDto.fromDraft(draft).toFormFields();
      expect(fields['upload[source]'], '');
      expect(fields['upload[rating]'], 'q');
      expect(fields['upload[tag_string]'], 'solo wolf');
      expect(fields['upload[as_pending]'], 'true');
    });

    test('joins up to 10 source URLs with newlines', () {
      final twelveUrls = List.generate(12, (i) => 'https://example.com/$i');
      final draft = UploadDraft(
        sourceType: MediaSourceType.remoteUrl,
        mediaUrl: 'https://d.furaffinity.net/art/wolf.png',
        sourceUrls: twelveUrls,
        generalTags: const ['solo'],
      );

      final fields = UploadRequestDto.fromDraft(draft).toFormFields();
      final lines = fields['upload[source]']!.split('\n');
      expect(lines.length, 10);
      expect(fields['upload[as_pending]'], 'true');
    });
  });

  group('UploadResponseDto', () {
    test('parses HTTP 412 duplicate response reason and location', () {
      final response = UploadResponseDto.fromJson(const {
        'success': false,
        'reason': 'duplicate',
        'location': '/posts/99999',
        'post_id': 99999,
      });

      expect(response.success, isFalse);
      expect(response.isDuplicate, isTrue);
      expect(response.postId, 99999);
      expect(response.location, '/posts/99999');
    });

    test(
      'UploadRequestDto omits upload[as_pending] when asPending is false',
      () {
        const draft = UploadDraft(
          sourceType: MediaSourceType.remoteUrl,
          mediaUrl: 'https://cdn.example/img.png',
          noAvailableSource: true,
        );
        final dto = UploadRequestDto.fromDraft(draft, asPending: false);
        final fields = dto.toFormFields();
        expect(fields.containsKey('upload[as_pending]'), isFalse);
      },
    );
  });
}
