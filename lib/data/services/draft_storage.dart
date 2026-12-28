import 'package:upload621/domain/models/saved_upload_draft.dart';

import 'draft_storage_stub.dart'
    if (dart.library.io) 'draft_storage_io.dart'
    as impl;

/// Persists upload drafts inside `~/.upload621/drafts/`.
class DraftStorage {
  DraftStorage({String? homeDirectoryPath})
    : _delegate = impl.createDraftStorage(homeDirectoryPath: homeDirectoryPath);

  final DraftStorageBackend _delegate;

  Future<List<SavedUploadDraft>> loadDrafts() => _delegate.loadDrafts();

  Future<void> saveDraft(SavedUploadDraft draft) => _delegate.saveDraft(draft);

  Future<void> deleteDraft(String id) => _delegate.deleteDraft(id);
}

/// Platform backend interface for [DraftStorage].
abstract interface class DraftStorageBackend {
  Future<List<SavedUploadDraft>> loadDrafts();
  Future<void> saveDraft(SavedUploadDraft draft);
  Future<void> deleteDraft(String id);
}
