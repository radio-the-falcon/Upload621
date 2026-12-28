import 'package:upload621/domain/models/saved_upload_draft.dart';

import 'draft_storage.dart';

DraftStorageBackend createDraftStorage({String? homeDirectoryPath}) =>
    MemoryDraftStorage();

/// In-memory fallback for non-IO platforms.
class MemoryDraftStorage implements DraftStorageBackend {
  final Map<String, SavedUploadDraft> _drafts = {};

  @override
  Future<List<SavedUploadDraft>> loadDrafts() async {
    final list = _drafts.values.toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  @override
  Future<void> saveDraft(SavedUploadDraft draft) async {
    _drafts[draft.id] = draft;
  }

  @override
  Future<void> deleteDraft(String id) async {
    _drafts.remove(id);
  }
}
