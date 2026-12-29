import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:upload621/data/repositories/upload_repository.dart';
import 'package:upload621/data/services/draft_storage.dart';
import 'package:upload621/data/services/e621_api_service.dart';
import 'package:upload621/domain/models/bulk_media_item.dart';
import 'package:upload621/domain/models/e621_pool.dart';
import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/domain/models/saved_upload_draft.dart';
import 'package:upload621/domain/models/upload_draft.dart';
import 'package:upload621/domain/models/upload_result.dart';
import 'package:upload621/ui/features/upload/view_models/upload_flow_view_model.dart';

class _RecordingUploadRepository implements UploadRepository {
  _RecordingUploadRepository({this.failOnFileName, this.customException});

  String? failOnFileName;
  Exception? customException;
  E621Pool existingPool = const E621Pool(
    id: 50,
    name: 'Existing_Comic',
    postIds: [10, 20],
    postCount: 2,
  );
  final List<String> uploadedFileNames = [];
  final List<String> uploadedMediaUrls = [];
  final List<String> uploadedParentIds = [];
  final List<PostRating> uploadedRatings = [];
  final List<List<String>> uploadedGeneralTags = [];
  final List<DateTime> requestTimestamps = [];
  final List<List<int>> updatedPoolPostIds = [];
  int createdPoolsCount = 0;
  int _nextPostId = 100;

  @override
  Future<UploadResult> submitUpload(
    UploadDraft draft, {
    void Function(double progress)? onProgress,
  }) async {
    requestTimestamps.add(DateTime.now());
    final name = draft.fileName ?? draft.mediaUrl;
    if (failOnFileName == name) {
      throw customException ?? Exception('Simulated failure for $name');
    }
    uploadedFileNames.add(name);
    uploadedMediaUrls.add(draft.mediaUrl);
    uploadedParentIds.add(draft.parentId);
    uploadedRatings.add(draft.rating);
    uploadedGeneralTags.add(draft.generalTags);
    final postId = _nextPostId++;
    return UploadResult(
      postId: postId,
      postUrl: 'https://e621.net/posts/$postId',
    );
  }

  @override
  Future<E621Pool> createPool({
    required String name,
    required String description,
    required PoolCategory category,
  }) async {
    requestTimestamps.add(DateTime.now());
    createdPoolsCount++;
    return E621Pool(
      id: 900,
      name: name,
      description: description,
      category: category,
    );
  }

  @override
  Future<E621Pool> getPool(int poolId) async {
    requestTimestamps.add(DateTime.now());
    return existingPool;
  }

  @override
  Future<List<E621Pool>> searchPools(String query) async {
    return [existingPool];
  }

  @override
  Future<E621Pool> updatePool({
    required int poolId,
    List<int>? postIds,
    String? name,
    String? description,
    PoolCategory? category,
  }) async {
    requestTimestamps.add(DateTime.now());
    final ids = postIds ?? const [];
    updatedPoolPostIds.add(ids);
    existingPool = E621Pool(
      id: poolId,
      name: name ?? 'Pool_$poolId',
      postIds: ids,
      postCount: ids.length,
    );
    return existingPool;
  }
}

void main() {
  List<BulkMediaItem> sampleItems() => [
    BulkMediaItem(
      id: '3',
      fileName: 'page_10.png',
      fileBytes: Uint8List.fromList([1]),
    ),
    BulkMediaItem(
      id: '1',
      fileName: 'page_1.png',
      fileBytes: Uint8List.fromList([2]),
    ),
    BulkMediaItem(
      id: '2',
      fileName: 'page_2.png',
      fileBytes: Uint8List.fromList([3]),
    ),
  ];

  test(
    'bulk upload sorts initially, uploads sequentially, and creates pool',
    () async {
      final repo = _RecordingUploadRepository();
      final vm = UploadFlowViewModel(
        uploadRepository: repo,
        minRequestInterval: const Duration(milliseconds: 50),
      );

      vm.setBulkFiles(sampleItems());
      expect(vm.draft.bulkItems.map((e) => e.fileName), [
        'page_1.png',
        'page_2.png',
        'page_10.png',
      ]);

      // Reorder page_10 before page_2
      vm.moveBulkItem(2, 1);
      expect(vm.draft.bulkItems.map((e) => e.fileName), [
        'page_1.png',
        'page_10.png',
        'page_2.png',
      ]);

      vm.setPoolMode(PoolActionMode.create);
      vm.setPoolName('My_Test_Comic');
      vm.setPoolCategory(PoolCategory.series);

      await vm.submitUpload();

      expect(repo.uploadedFileNames, [
        'page_1.png',
        'page_10.png',
        'page_2.png',
      ]);
      expect(repo.createdPoolsCount, 1);
      expect(repo.updatedPoolPostIds.single, [100, 101, 102]);
      expect(vm.completedPool?.id, 900);

      // Verify rate-limit spacing between every consecutive API call
      for (var i = 1; i < repo.requestTimestamps.length; i++) {
        final delta = repo.requestTimestamps[i].difference(
          repo.requestTimestamps[i - 1],
        );
        expect(delta.inMilliseconds, greaterThanOrEqualTo(45));
      }
    },
  );

  test(
    'continues past failed item, allows retry, and appends to existing pool',
    () async {
      final repo = _RecordingUploadRepository(failOnFileName: 'page_2.png');
      final vm = UploadFlowViewModel(
        uploadRepository: repo,
        minRequestInterval: Duration.zero,
      );

      vm.setBulkFiles(sampleItems());
      vm.setPoolMode(PoolActionMode.existing);
      vm.selectExistingPool(repo.existingPool);

      await vm.submitUpload();

      // page_1 and page_10 succeeded; page_2 failed; pool not updated yet.
      expect(repo.uploadedFileNames, ['page_1.png', 'page_10.png']);
      expect(vm.draft.bulkItems[1].uploadStatus, BulkItemUploadStatus.failed);
      expect(vm.completedPool, isNull);

      // Clear failure and retry only failed item
      repo.failOnFileName = null;
      await vm.retryFailedBulkItems();

      expect(repo.uploadedFileNames, [
        'page_1.png',
        'page_10.png',
        'page_2.png',
      ]);
      // Existing pool had [10, 20]; new posts are [100 (p1), 102 (p2), 101 (p10)] in sequence!
      expect(repo.updatedPoolPostIds.single, [10, 20, 100, 102, 101]);
      expect(vm.completedPool?.id, 50);
    },
  );

  test('useFirstAsParent sets first uploaded post ID as parent for subsequent items', () async {
    final repo = _RecordingUploadRepository();
    final vm = UploadFlowViewModel(
      uploadRepository: repo,
      minRequestInterval: Duration.zero,
    );

    vm.setBulkFiles(sampleItems());
    vm.setParentId('999999');
    vm.setUseFirstAsParent(true);

    await vm.submitUpload();

    // First image has no parent; 2nd and 3rd use the first image's postId (100).
    expect(repo.uploadedParentIds, ['', '100', '100']);
  });

  test(
    'setBulkItemRating overrides batch rating for individual items',
    () async {
      final repo = _RecordingUploadRepository();
      final vm = UploadFlowViewModel(
        uploadRepository: repo,
        minRequestInterval: Duration.zero,
      );

      vm.setBulkFiles(sampleItems());
      vm.setRating(PostRating.safe);
      vm.setBulkItemRating(1, PostRating.explicit);
      vm.setBulkItemRating(2, PostRating.questionable);

      await vm.submitUpload();

      expect(repo.uploadedRatings, [
        PostRating.safe,
        PostRating.explicit,
        PostRating.questionable,
      ]);
    },
  );

  test(
    'setRating resets per-image rating overrides back to batch rating',
    () async {
      final repo = _RecordingUploadRepository();
      final vm = UploadFlowViewModel(
        uploadRepository: repo,
        minRequestInterval: Duration.zero,
      );

      vm.setBulkFiles(sampleItems());
      vm.setRating(PostRating.safe);
      vm.setBulkItemRating(1, PostRating.explicit);
      expect(vm.draft.bulkItems[1].ratingOverride, PostRating.explicit);

      vm.setRating(PostRating.questionable);
      expect(vm.draft.bulkItems.every((i) => i.ratingOverride == null), isTrue);

      await vm.submitUpload();
      expect(repo.uploadedRatings, [
        PostRating.questionable,
        PostRating.questionable,
        PostRating.questionable,
      ]);
    },
  );

  test('addBulkItemTag merges item-specific tags with batch general tags on upload', () async {
    final repo = _RecordingUploadRepository();
    final vm = UploadFlowViewModel(
      uploadRepository: repo,
      minRequestInterval: Duration.zero,
    );

    vm.setBulkFiles(sampleItems());
    vm.addGeneralTag('shared_tag');
    vm.addBulkItemTag(0, 'page_one_only');
    vm.addBulkItemTag(2, 'climax');

    await vm.submitUpload();

    expect(repo.uploadedGeneralTags, [
      ['shared_tag', 'page_one_only'],
      ['shared_tag'],
      ['shared_tag', 'climax'],
    ]);
  });

  test('saveFailedAsDraft saves only uncompleted items and preserves first parentId', () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'upload621_failed_draft_',
    );
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final repo = _RecordingUploadRepository(failOnFileName: 'page_2.png');
    final storage = DraftStorage(homeDirectoryPath: tempDir.path);
    final vm = UploadFlowViewModel(
      uploadRepository: repo,
      draftStorage: storage,
      minRequestInterval: Duration.zero,
    );

    vm.setBulkFiles(sampleItems());
    vm.setUseFirstAsParent(true);
    await vm.submitUpload();

    // page_1 (id 100) and page_10 (id 101) succeeded; page_2 failed.
    final saved = await vm.saveFailedAsDraft();
    expect(saved.isRetryLater, isTrue);
    expect(saved.draft.isBulk, isFalse);
    expect(saved.draft.fileName, 'page_2.png');
    expect(saved.draft.parentId, '100');

    final loaded = await storage.loadDrafts();
    expect(loaded, hasLength(1));
    expect(loaded.first.isRetryLater, isTrue);
    expect(loaded.first.draft.fileName, 'page_2.png');
    expect(loaded.first.draft.parentId, '100');
  });

  test('shows specific queue limit message on HTTP 412 and retains created pool on retry draft', () async {
    final tempDir = Directory.systemTemp.createTempSync('upload621_412_draft_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final repo = _RecordingUploadRepository(
      failOnFileName: 'page_2.png',
      customException: const E621ApiException('Upload limit', statusCode: 412),
    );
    final storage = DraftStorage(homeDirectoryPath: tempDir.path);
    final vm = UploadFlowViewModel(
      uploadRepository: repo,
      draftStorage: storage,
      minRequestInterval: Duration.zero,
    );

    vm.setBulkFiles(sampleItems());
    vm.setPoolMode(PoolActionMode.create);
    vm.setPoolName('Retry_Pool');
    await vm.submitUpload();

    expect(
      vm.draft.bulkItems[1].errorMessage,
      'Error 412 Precondition Failed: Some condition failed. Typically, this means your upload is invalid, a duplicate, or you have reached your upload queue/limit. You can try again later after your posts have been reviewed/approved. (Upload limit)',
    );

    final saved = await vm.saveFailedAsDraft();
    expect(repo.createdPoolsCount, 1);
    expect(repo.updatedPoolPostIds.single, [100, 101]);
    expect(saved.isRetryLater, isTrue);
    expect(saved.draft.poolDraft.mode, PoolActionMode.existing);
    expect(saved.draft.poolDraft.existingPoolId, 900);
    expect(saved.draft.poolDraft.pendingSlotPostIds, [100, null, 101]);
  });

  test('resumeDraft lands on Review & Upload for retry drafts, detects missing files, and preserves pool order', () async {
    final tempDir = Directory.systemTemp.createTempSync(
      'upload621_retry_order_',
    );
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final repo = _RecordingUploadRepository(failOnFileName: 'page_2.png');
    final storage = DraftStorage(homeDirectoryPath: tempDir.path);
    final vm = UploadFlowViewModel(
      uploadRepository: repo,
      draftStorage: storage,
      minRequestInterval: Duration.zero,
    );

    vm.setBulkFiles(sampleItems());
    vm.setPoolMode(PoolActionMode.existing);
    vm.selectExistingPool(repo.existingPool);
    await vm.submitUpload();

    // page_1 (100) & page_10 (101) succeeded; page_2 failed; pool has [10, 20, 100, 101].
    final saved = await vm.saveFailedAsDraft();
    expect(repo.updatedPoolPostIds.last, [10, 20, 100, 101]);

    // Simulate missing file check on resume (page_2 has no filePath here; test with missing path).
    final missingDraft = SavedUploadDraft(
      id: 'missing_test',
      savedAt: DateTime.now().toUtc(),
      isRetryLater: true,
      draft: saved.draft.copyWith(
        filePath: '${tempDir.path}/does_not_exist.png',
      ),
    );
    await vm.resumeDraft(missingDraft);
    expect(vm.currentStep, UploadStep.reviewAndUpload);
    expect(vm.missingDraftFiles, ['page_2.png']);

    // Now resume the saved draft and complete page_2 (102) -> pool order becomes [10, 20, 100, 102, 101].
    await vm.resumeDraft(saved);
    expect(vm.currentStep, UploadStep.reviewAndUpload);
    repo.failOnFileName = null;
    await vm.submitUpload();

    expect(repo.updatedPoolPostIds.last, [10, 20, 100, 102, 101]);
  });

  test('addRemoteUrls creates reorderable bulk queue and uploads URLs sequentially', () async {
    final repo = _RecordingUploadRepository();
    final vm = UploadFlowViewModel(
      uploadRepository: repo,
      minRequestInterval: Duration.zero,
    );

    vm.addRemoteUrls([
      'https://d.furaffinity.net/art/page_1.png',
      'https://d.furaffinity.net/art/page_2.png',
    ]);

    expect(vm.draft.isBulk, isTrue);
    expect(vm.draft.bulkItems.every((i) => i.isRemote), isTrue);

    vm.moveBulkItem(1, 0);
    await vm.submitUpload();

    expect(repo.uploadedMediaUrls, [
      'https://d.furaffinity.net/art/page_2.png',
      'https://d.furaffinity.net/art/page_1.png',
    ]);
  });
}
