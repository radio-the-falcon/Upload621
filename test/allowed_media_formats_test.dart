import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/domain/models/allowed_media_formats.dart';

void main() {
  group('AllowedMediaFormats', () {
    test('accepts all allowed extensions within size limits', () {
      expect(
        AllowedMediaFormats.validateLocalFile(
          fileName: 'art.png',
          sizeBytes: 100 * 1024 * 1024,
        ),
        isNull,
      );
      expect(
        AllowedMediaFormats.validateLocalFile(
          fileName: 'photo.JPEG',
          sizeBytes: 10 * 1024 * 1024,
        ),
        isNull,
      );
      expect(
        AllowedMediaFormats.validateLocalFile(
          fileName: 'anim.gif',
          sizeBytes: 20 * 1024 * 1024,
        ),
        isNull,
      );
      expect(
        AllowedMediaFormats.validateLocalFile(
          fileName: 'clip.webm',
          sizeBytes: 50 * 1024 * 1024,
        ),
        isNull,
      );
      expect(
        AllowedMediaFormats.validateLocalFile(
          fileName: 'video.mp4',
          sizeBytes: 99 * 1024 * 1024,
        ),
        isNull,
      );
    });

    test('rejects .apng and .mkv with helpful messages', () {
      expect(
        AllowedMediaFormats.validateLocalFile(fileName: 'anim.apng'),
        contains('.png'),
      );
      expect(
        AllowedMediaFormats.validateLocalFile(fileName: 'movie.mkv'),
        contains('Unsupported file type'),
      );
    });

    test(
      'enforces 20 MiB limit for GIF and 100 MiB limit for PNG/WebM/MP4',
      () {
        expect(
          AllowedMediaFormats.validateLocalFile(
            fileName: 'large.gif',
            sizeBytes: 21 * 1024 * 1024,
          ),
          contains('20 MiB'),
        );
        expect(
          AllowedMediaFormats.validateLocalFile(
            fileName: 'large.png',
            sizeBytes: 101 * 1024 * 1024,
          ),
          contains('100 MiB'),
        );
      },
    );
  });
}
