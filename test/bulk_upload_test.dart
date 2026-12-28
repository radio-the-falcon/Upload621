import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/domain/models/bulk_media_item.dart';
import 'package:upload621/domain/models/e621_pool.dart';
import 'package:upload621/domain/models/saved_upload_draft.dart';
import 'package:upload621/domain/models/upload_draft.dart';

void main() {
  group('naturalSortMediaItems', () {
    test(
      'orders numbered filenames numerically instead of lexicographically',
      () {
        final items = [
          const BulkMediaItem(id: '10', fileName: 'page_10.png'),
          const BulkMediaItem(id: '2', fileName: 'page_2.png'),
          const BulkMediaItem(id: '1', fileName: 'page_1.png'),
          const BulkMediaItem(id: '20', fileName: 'page_20.png'),
          const BulkMediaItem(id: '3', fileName: 'page_3.png'),
        ];

        final sorted = naturalSortMediaItems(items);
        expect(sorted.map((e) => e.fileName).toList(), [
          'page_1.png',
          'page_2.png',
          'page_3.png',
          'page_10.png',
          'page_20.png',
        ]);
      },
    );

    test('handles zero-padded and mixed-case filenames', () {
      final items = [
        const BulkMediaItem(id: 'c', fileName: 'Ch2_02.jpg'),
        const BulkMediaItem(id: 'a', fileName: 'ch1_10.jpg'),
        const BulkMediaItem(id: 'b', fileName: 'ch1_02.jpg'),
      ];

      final sorted = naturalSortMediaItems(items);
      expect(sorted.map((e) => e.fileName).toList(), [
        'ch1_02.jpg',
        'ch1_10.jpg',
        'Ch2_02.jpg',
      ]);
    });
  });

  group('SavedUploadDraft bulk & pool serialization', () {
    test('round-trips bulkItems and poolDraft through JSON', () {
      final original = SavedUploadDraft(
        id: 'draft_bulk_1',
        savedAt: DateTime.utc(2026, 12, 28, 12, 0),
        draft: const UploadDraft(
          sourceType: MediaSourceType.localFile,
          bulkItems: [
            BulkMediaItem(
              id: 'a',
              fileName: 'p1.png',
              filePath: '/tmp/p1.png',
              fileSizeBytes: 1234,
            ),
            BulkMediaItem(
              id: 'b',
              fileName: 'p2.png',
              filePath: '/tmp/p2.png',
              fileSizeBytes: 5678,
            ),
          ],
          poolDraft: PoolDraft(
            mode: PoolActionMode.create,
            name: 'Comic_Run',
            description: 'Pages 1-2',
            category: PoolCategory.series,
          ),
        ),
      );

      final decoded = SavedUploadDraft.fromJson(original.toJson());
      expect(decoded.draft.isBulk, isTrue);
      expect(decoded.draft.bulkItems.map((e) => e.fileName), [
        'p1.png',
        'p2.png',
      ]);
      expect(decoded.draft.poolDraft.mode, PoolActionMode.create);
      expect(decoded.draft.poolDraft.name, 'Comic_Run');
      expect(decoded.draft.poolDraft.description, 'Pages 1-2');
      expect(decoded.draft.poolDraft.category, PoolCategory.series);
    });
  });
}
