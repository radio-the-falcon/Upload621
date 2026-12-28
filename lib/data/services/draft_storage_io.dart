import 'dart:convert';
import 'dart:io';

import 'package:upload621/domain/models/saved_upload_draft.dart';

import 'credentials_storage_io.dart';
import 'draft_storage.dart';

DraftStorageBackend createDraftStorage({String? homeDirectoryPath}) =>
    IoDraftStorage(homeDirectoryPath: homeDirectoryPath);

/// Native implementation storing draft JSON files in `~/.upload621/drafts/`.
class IoDraftStorage implements DraftStorageBackend {
  IoDraftStorage({String? homeDirectoryPath})
    : _homeDirectoryPath = homeDirectoryPath;

  final String? _homeDirectoryPath;

  Future<Directory?> _resolveDraftsDir() async {
    final credStorage = IoCredentialsStorage(
      homeDirectoryPath: _homeDirectoryPath,
    );
    final rootDir = await credStorage.ensureRootDirectory();
    if (rootDir == null) return null;
    return Directory('${rootDir.path}${Platform.pathSeparator}drafts');
  }

  File _draftFile(Directory draftsDir, String id) {
    final safeId = id.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    return File('${draftsDir.path}${Platform.pathSeparator}$safeId.json');
  }

  @override
  Future<List<SavedUploadDraft>> loadDrafts() async {
    final draftsDir = await _resolveDraftsDir();
    if (draftsDir == null || !await draftsDir.exists()) return const [];

    final drafts = <SavedUploadDraft>[];
    await for (final entity in draftsDir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final raw = await entity.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          drafts.add(SavedUploadDraft.fromJson(decoded));
        }
      } catch (_) {
        // Skip unreadable or malformed draft files.
      }
    }

    drafts.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return drafts;
  }

  @override
  Future<void> saveDraft(SavedUploadDraft draft) async {
    final draftsDir = await _resolveDraftsDir();
    if (draftsDir == null) {
      throw StateError('Could not determine user home directory.');
    }
    await draftsDir.create(recursive: true);
    final file = _draftFile(draftsDir, draft.id);
    await file.writeAsString(draft.toPrettyJson());
  }

  @override
  Future<void> deleteDraft(String id) async {
    final draftsDir = await _resolveDraftsDir();
    if (draftsDir == null || !await draftsDir.exists()) return;
    final file = _draftFile(draftsDir, id);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
