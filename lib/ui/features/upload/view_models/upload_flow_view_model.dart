import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:upload621/data/repositories/upload_repository.dart';
import 'package:upload621/data/services/draft_storage.dart';
import 'package:upload621/data/services/e621_api_service.dart';
import 'package:upload621/domain/models/allowed_media_formats.dart';
import 'package:upload621/domain/models/bulk_media_item.dart';
import 'package:upload621/domain/models/character_options.dart';
import 'package:upload621/domain/models/e621_pool.dart';
import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/domain/models/saved_upload_draft.dart';
import 'package:upload621/domain/models/tag_search_result.dart';
import 'package:upload621/domain/models/upload_draft.dart';
import 'package:upload621/domain/models/upload_result.dart';

/// Identifies which screen is currently active in the upload wizard.
enum UploadStep {
  selectMedia,
  postDetails,
  charactersAndSpecies,
  postTags,
  poolSetup,
  reviewAndUpload,
}

typedef TagSearcher = Future<List<TagSearchResult>> Function(
  String query, {
  List<int>? categories,
});

/// Manages state across the 5-step imageboard upload flow.
class UploadFlowViewModel extends ChangeNotifier {
  UploadFlowViewModel({
    required UploadRepository uploadRepository,
    TagSearcher? tagSearcher,
    DraftStorage? draftStorage,
    Duration minRequestInterval = const Duration(milliseconds: 550),
  }) : _uploadRepository = uploadRepository,
       _tagSearcher = tagSearcher,
       _draftStorage = draftStorage ?? DraftStorage(),
       _minRequestInterval = minRequestInterval;

  final UploadRepository _uploadRepository;
  final TagSearcher? _tagSearcher;
  final DraftStorage _draftStorage;
  final Duration _minRequestInterval;
  DateTime? _lastApiRequestAt;

  String? _activeDraftId;
  String? get activeDraftId => _activeDraftId;

  Future<List<TagSearchResult>> searchTags(
    String query, {
    List<int>? categories,
  }) {
    final searcher = _tagSearcher;
    if (searcher == null) return Future.value(const []);
    return searcher(query, categories: categories);
  }

  UploadStep _currentStep = UploadStep.selectMedia;
  UploadStep get currentStep => _currentStep;

  UploadDraft _draft = const UploadDraft();
  UploadDraft get draft => _draft;

  bool _isUploading = false;
  bool get isUploading => _isUploading;

  double? _uploadProgress;
  double? get uploadProgress => _uploadProgress;

  UploadResult? _uploadResult;
  UploadResult? get uploadResult => _uploadResult;

  E621Pool? _completedPool;
  E621Pool? get completedPool => _completedPool;

  bool _isApplyingPool = false;
  bool get isApplyingPool => _isApplyingPool;

  String? _poolErrorMessage;
  String? get poolErrorMessage => _poolErrorMessage;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  List<String> _missingDraftFiles = const [];
  List<String> get missingDraftFiles => _missingDraftFiles;

  static const int minimumTagCount = 10;

  bool get isParentIdValid {
    if (_draft.isBulk && _draft.useFirstAsParent) return true;
    final trimmed = _draft.parentId.trim();
    return trimmed.isEmpty || RegExp(r'^\d+$').hasMatch(trimmed);
  }

  static bool isValidHttpUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  bool get areSourceUrlsValid =>
      _draft.noAvailableSource || _draft.sourceUrls.every(isValidHttpUrl);

  bool get canProceedFromMedia => _draft.hasMedia;

  bool get canProceedFromDetails =>
      _draft.hasValidSource && isParentIdValid && areSourceUrlsValid;

  bool get canProceedFromCharacters => true;

  bool get canProceedFromTags => _draft.countedTagCount >= minimumTagCount;

  bool get canProceedFromPool => _draft.poolDraft.isValid;

  /// Selects a single local media file for upload.
  void setLocalFile({
    required String fileName,
    String? filePath,
    Uint8List? bytes,
    Uint8List? thumbnailBytes,
    int? fileSizeBytes,
  }) {
    _draft = _draft.copyWith(
      sourceType: MediaSourceType.localFile,
      fileName: fileName,
      filePath: filePath,
      fileBytes: bytes,
      thumbnailBytes: thumbnailBytes,
      fileSizeBytes: fileSizeBytes,
      mediaUrl: '',
      bulkItems: const [],
    );
    _clearResultAndError();
    notifyListeners();
  }

  /// Sets multiple local files for bulk upload, initially sorted by filename.
  void setBulkFiles(List<BulkMediaItem> items) {
    if (items.isEmpty) {
      clearMedia();
      return;
    }
    if (items.length == 1) {
      final only = items.first;
      if (only.isRemote) {
        setMediaUrl(only.mediaUrl!);
      } else {
        setLocalFile(
          fileName: only.fileName,
          filePath: only.filePath,
          bytes: only.fileBytes,
          thumbnailBytes: only.thumbnailBytes,
          fileSizeBytes: only.fileSizeBytes,
        );
      }
      return;
    }
    final sorted = naturalSortMediaItems(items);
    _draft = _draft.copyWith(
      sourceType: MediaSourceType.localFile,
      mediaUrl: '',
      clearFile: true,
      bulkItems: sorted,
    );
    _clearResultAndError();
    notifyListeners();
  }

  /// Appends additional local files to the current selection (entering bulk mode if 2+).
  void addBulkFiles(List<BulkMediaItem> items) {
    if (items.isEmpty) return;

    final existing = <BulkMediaItem>[
      if (_draft.bulkItems.isNotEmpty)
        ..._draft.bulkItems
      else if (_draft.sourceType == MediaSourceType.localFile &&
          _draft.fileName != null)
        BulkMediaItem(
          id: _draft.filePath ?? _draft.fileName!,
          fileName: _draft.fileName!,
          filePath: _draft.filePath,
          fileBytes: _draft.fileBytes,
          thumbnailBytes: _draft.thumbnailBytes,
          fileSizeBytes: _draft.fileSizeBytes,
        ),
    ];

    final seenKeys = {
      for (final item in existing)
        item.isRemote ? item.mediaUrl! : (item.filePath ?? item.fileName),
    };
    final additions = <BulkMediaItem>[];
    for (final item in items) {
      final key = item.isRemote
          ? item.mediaUrl!
          : (item.filePath ?? item.fileName);
      if (seenKeys.add(key)) {
        additions.add(item);
      }
    }

    final combined = [...existing, ...additions];
    if (combined.length <= 1) {
      setBulkFiles(combined);
      return;
    }

    // If we just transitioned from 0/1 to bulk, sort naturally; otherwise append.
    final nextList = existing.length <= 1
        ? naturalSortMediaItems(combined)
        : combined;
    _draft = _draft.copyWith(
      sourceType: MediaSourceType.localFile,
      mediaUrl: '',
      clearFile: true,
      bulkItems: nextList,
    );
    _clearResultAndError();
    notifyListeners();
  }

  /// Reorders an item in [UploadDraft.bulkItems] (compatible with `ReorderableListView`).
  void reorderBulkItems(int oldIndex, int newIndex) {
    final items = [..._draft.bulkItems];
    if (oldIndex < 0 || oldIndex >= items.length) return;
    var target = newIndex;
    if (oldIndex < target) target -= 1;
    if (target < 0 || target >= items.length || target == oldIndex) return;
    final moved = items.removeAt(oldIndex);
    items.insert(target, moved);
    _draft = _draft.copyWith(bulkItems: items);
    notifyListeners();
  }

  /// Moves a bulk item directly from [fromIndex] to [toIndex].
  void moveBulkItem(int fromIndex, int toIndex) {
    final items = [..._draft.bulkItems];
    if (fromIndex < 0 ||
        fromIndex >= items.length ||
        toIndex < 0 ||
        toIndex >= items.length ||
        fromIndex == toIndex) {
      return;
    }
    final moved = items.removeAt(fromIndex);
    items.insert(toIndex, moved);
    _draft = _draft.copyWith(bulkItems: items);
    notifyListeners();
  }

  /// Removes a bulk item at [index], falling back to single-file mode if 1 remains.
  void removeBulkItem(int index) {
    final items = [..._draft.bulkItems];
    if (index < 0 || index >= items.length) return;
    items.removeAt(index);
    if (items.length == 1) {
      final only = items.first;
      if (only.isRemote) {
        setMediaUrl(only.mediaUrl!);
      } else {
        setLocalFile(
          fileName: only.fileName,
          filePath: only.filePath,
          bytes: only.fileBytes,
          thumbnailBytes: only.thumbnailBytes,
          fileSizeBytes: only.fileSizeBytes,
        );
      }
      return;
    }
    _draft = _draft.copyWith(bulkItems: items);
    _clearResultAndError();
    notifyListeners();
  }

  /// Re-sorts the current bulk items naturally by filename.
  void sortBulkItemsByFilename() {
    if (_draft.bulkItems.length < 2) return;
    _draft = _draft.copyWith(
      bulkItems: naturalSortMediaItems(_draft.bulkItems),
    );
    notifyListeners();
  }

  /// Sets a per-image explicitness rating override for the bulk item at [index].
  void setBulkItemRating(int index, PostRating rating) {
    if (index < 0 || index >= _draft.bulkItems.length) return;
    _updateBulkItemAt(
      index,
      _draft.bulkItems[index].copyWith(ratingOverride: rating),
    );
  }

  void addBulkItemTag(int index, String rawTag) {
    if (index < 0 || index >= _draft.bulkItems.length) return;
    final normalized = rawTag.trim().toLowerCase();
    final item = _draft.bulkItems[index];
    if (normalized.isEmpty ||
        _containsTagIgnoreCase(normalized) ||
        item.additionalTags.any((t) => t.toLowerCase() == normalized)) {
      return;
    }
    _updateBulkItemAt(
      index,
      item.copyWith(additionalTags: [...item.additionalTags, normalized]),
    );
  }

  void updateBulkItemTag(int index, int tagIndex, String rawTag) {
    if (index < 0 || index >= _draft.bulkItems.length) return;
    final item = _draft.bulkItems[index];
    final updated = _updateTagInList(
      item.additionalTags,
      tagIndex,
      rawTag.toLowerCase(),
    );
    if (updated == null) return;
    _updateBulkItemAt(index, item.copyWith(additionalTags: updated));
  }

  void removeBulkItemTag(int index, int tagIndex) {
    if (index < 0 || index >= _draft.bulkItems.length) return;
    final item = _draft.bulkItems[index];
    if (tagIndex < 0 || tagIndex >= item.additionalTags.length) return;
    final updated = [...item.additionalTags]..removeAt(tagIndex);
    _updateBulkItemAt(index, item.copyWith(additionalTags: updated));
  }

  /// All remote URLs currently in the upload (single URL or remote items in bulk).
  List<String> get remoteUrls {
    if (_draft.bulkItems.isNotEmpty) {
      return [
        for (final item in _draft.bulkItems)
          if (item.isRemote) item.mediaUrl!,
      ];
    }
    if (_draft.sourceType == MediaSourceType.remoteUrl &&
        _draft.mediaUrl.trim().isNotEmpty) {
      return [_draft.mediaUrl.trim()];
    }
    return const [];
  }

  /// Adds a single remote URL (splitting on whitespace if pasted in bulk).
  void addRemoteUrl(String rawUrl) {
    final parts = rawUrl
        .split(RegExp(r'[\s\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    addRemoteUrls(parts);
  }

  /// Updates the remote URL at [remoteIndex] (within [remoteUrls]).
  void updateRemoteUrlAt(int remoteIndex, String rawUrl) {
    final normalized = rawUrl.trim();
    if (normalized.isEmpty) {
      removeRemoteUrlAt(remoteIndex);
      return;
    }

    if (_draft.bulkItems.isEmpty) {
      if (remoteIndex == 0 && _draft.sourceType == MediaSourceType.remoteUrl) {
        setMediaUrl(normalized);
      }
      return;
    }

    var currentRemote = 0;
    for (var i = 0; i < _draft.bulkItems.length; i++) {
      final item = _draft.bulkItems[i];
      if (!item.isRemote) continue;
      if (currentRemote == remoteIndex) {
        final updated = _bulkItemFromUrl(normalized).copyWith(
          ratingOverride: item.ratingOverride,
          additionalTags: item.additionalTags,
        );
        _updateBulkItemAt(i, updated);
        return;
      }
      currentRemote++;
    }
  }

  /// Removes the remote URL at [remoteIndex] (within [remoteUrls]).
  void removeRemoteUrlAt(int remoteIndex) {
    if (_draft.bulkItems.isEmpty) {
      if (remoteIndex == 0 && _draft.sourceType == MediaSourceType.remoteUrl) {
        clearMedia();
      }
      return;
    }

    var currentRemote = 0;
    for (var i = 0; i < _draft.bulkItems.length; i++) {
      if (!_draft.bulkItems[i].isRemote) continue;
      if (currentRemote == remoteIndex) {
        removeBulkItem(i);
        return;
      }
      currentRemote++;
    }
  }

  /// Adds one or more remote URLs to the current upload (entering bulk mode if 2+).
  void addRemoteUrls(List<String> rawUrls) {
    final cleaned = [
      for (final raw in rawUrls)
        if (raw.trim().isNotEmpty) raw.trim(),
    ];
    if (cleaned.isEmpty) return;

    final existing = <BulkMediaItem>[
      if (_draft.bulkItems.isNotEmpty)
        ..._draft.bulkItems
      else if (_draft.sourceType == MediaSourceType.localFile &&
          _draft.fileName != null)
        BulkMediaItem(
          id: _draft.filePath ?? _draft.fileName!,
          fileName: _draft.fileName!,
          filePath: _draft.filePath,
          fileBytes: _draft.fileBytes,
          thumbnailBytes: _draft.thumbnailBytes,
          fileSizeBytes: _draft.fileSizeBytes,
        )
      else if (_draft.sourceType == MediaSourceType.remoteUrl &&
          _draft.mediaUrl.trim().isNotEmpty)
        _bulkItemFromUrl(_draft.mediaUrl.trim()),
    ];

    final seenKeys = {
      for (final item in existing)
        item.isRemote ? item.mediaUrl! : (item.filePath ?? item.fileName),
    };
    final additions = <BulkMediaItem>[
      for (final url in cleaned)
        if (seenKeys.add(url)) _bulkItemFromUrl(url),
    ];

    final combined = [...existing, ...additions];
    if (combined.length == 1 && combined.first.isRemote) {
      setMediaUrl(combined.first.mediaUrl!);
      return;
    }

    _draft = _draft.copyWith(
      sourceType: MediaSourceType.remoteUrl,
      mediaUrl: '',
      clearFile: true,
      bulkItems: combined,
    );
    _clearResultAndError();
    notifyListeners();
  }

  static BulkMediaItem _bulkItemFromUrl(String url) {
    final uri = Uri.tryParse(url);
    final segments =
        uri?.pathSegments.where((s) => s.isNotEmpty).toList() ?? [];
    final fileName = segments.isNotEmpty ? segments.last : url;
    return BulkMediaItem(id: 'url_$url', fileName: fileName, mediaUrl: url);
  }

  /// Sets a remote image URL for upload.
  void setMediaUrl(String url) {
    final trimmed = url.trim();
    _draft = _draft.copyWith(
      sourceType: trimmed.isEmpty
          ? MediaSourceType.none
          : MediaSourceType.remoteUrl,
      mediaUrl: url,
      clearFile: true,
      bulkItems: const [],
    );
    _clearResultAndError();
    notifyListeners();
  }

  /// Clears any selected file(s) or pasted URL.
  void clearMedia() {
    _draft = _draft.copyWith(
      sourceType: MediaSourceType.none,
      mediaUrl: '',
      clearFile: true,
      bulkItems: const [],
    );
    _clearResultAndError();
    notifyListeners();
  }

  void setPoolMode(PoolActionMode mode) {
    _draft = _draft.copyWith(poolDraft: _draft.poolDraft.copyWith(mode: mode));
    _poolErrorMessage = null;
    notifyListeners();
  }

  void setPoolName(String name) {
    _draft = _draft.copyWith(poolDraft: _draft.poolDraft.copyWith(name: name));
    notifyListeners();
  }

  void setPoolDescription(String description) {
    _draft = _draft.copyWith(
      poolDraft: _draft.poolDraft.copyWith(description: description),
    );
    notifyListeners();
  }

  void setPoolCategory(PoolCategory category) {
    _draft = _draft.copyWith(
      poolDraft: _draft.poolDraft.copyWith(category: category),
    );
    notifyListeners();
  }

  void selectExistingPool(E621Pool? pool) {
    _draft = _draft.copyWith(
      poolDraft: pool == null
          ? _draft.poolDraft.copyWith(clearExistingPool: true)
          : _draft.poolDraft.copyWith(
              existingPool: pool,
              existingPoolId: pool.id,
            ),
    );
    _poolErrorMessage = null;
    notifyListeners();
  }

  Future<List<E621Pool>> searchPools(String query) {
    return _uploadRepository.searchPools(query);
  }

  Future<E621Pool> loadPoolById(int poolId) async {
    final pool = await _uploadRepository.getPool(poolId);
    selectExistingPool(pool);
    return pool;
  }

  void setRating(PostRating rating) {
    _draft = _draft.copyWith(
      rating: rating,
      bulkItems: [
        for (final item in _draft.bulkItems)
          item.copyWith(clearRatingOverride: true),
      ],
    );
    notifyListeners();
  }

  void toggleCharacterSex(CharacterSex sex) {
    final updatedSexes = {..._draft.selectedSexes};
    if (!updatedSexes.add(sex)) {
      updatedSexes.remove(sex);
    }

    final validComboTags = generateSexCombinations(updatedSexes)
        .map((combo) => combo.tag)
        .toSet();
    final prunedCombos = _draft.selectedSexCombinations
        .where(validComboTags.contains)
        .toSet();

    _draft = _draft.copyWith(
      selectedSexes: updatedSexes,
      selectedSexCombinations: prunedCombos,
    );
    notifyListeners();
  }

  void toggleSexCombination(String comboTag) {
    final updated = {..._draft.selectedSexCombinations};
    if (!updated.add(comboTag)) {
      updated.remove(comboTag);
    }
    _draft = _draft.copyWith(selectedSexCombinations: updated);
    notifyListeners();
  }

  void toggleCharacterCount(CharacterCount count) {
    final updated = {..._draft.selectedCharacterCounts};
    if (!updated.add(count)) {
      updated.remove(count);
    }
    _draft = _draft.copyWith(selectedCharacterCounts: updated);
    notifyListeners();
  }

  bool _containsTagIgnoreCase(String candidate) {
    final lower = candidate.toLowerCase();
    return _draft.allTags.any((t) => t.toLowerCase() == lower);
  }

  void addCharacterName(String rawName) {
    final normalized = rawName.trim().toLowerCase();
    if (normalized.isEmpty || _containsTagIgnoreCase(normalized)) return;
    _draft = _draft.copyWith(
      characterNames: [..._draft.characterNames, normalized],
    );
    notifyListeners();
  }

  void updateCharacterName(int index, String rawName) {
    final updated = _updateTagInList(_draft.characterNames, index, rawName);
    if (updated == null) return;
    _draft = _draft.copyWith(characterNames: updated);
    notifyListeners();
  }

  void removeCharacterName(int index) {
    if (index < 0 || index >= _draft.characterNames.length) return;
    final updated = [..._draft.characterNames]..removeAt(index);
    _draft = _draft.copyWith(characterNames: updated);
    notifyListeners();
  }

  void toggleBodyType(BodyType bodyType) {
    final updated = {..._draft.selectedBodyTypes};
    if (!updated.add(bodyType)) {
      updated.remove(bodyType);
    }
    _draft = _draft.copyWith(selectedBodyTypes: updated);
    notifyListeners();
  }

  void addSpeciesTag(String rawTag) {
    final normalized = rawTag.trim().toLowerCase();
    if (normalized.isEmpty || _containsTagIgnoreCase(normalized)) return;
    _draft = _draft.copyWith(speciesTags: [..._draft.speciesTags, normalized]);
    notifyListeners();
  }

  void updateSpeciesTag(int index, String rawTag) {
    final updated = _updateTagInList(_draft.speciesTags, index, rawTag);
    if (updated == null) return;
    _draft = _draft.copyWith(speciesTags: updated);
    notifyListeners();
  }

  void removeSpeciesTag(int index) {
    if (index < 0 || index >= _draft.speciesTags.length) return;
    final updated = [..._draft.speciesTags]..removeAt(index);
    _draft = _draft.copyWith(speciesTags: updated);
    notifyListeners();
  }

  void addGeneralTag(String rawTag) {
    final normalized = rawTag.trim().toLowerCase();
    if (normalized.isEmpty || _containsTagIgnoreCase(normalized)) return;

    _draft = _draft.copyWith(generalTags: [..._draft.generalTags, normalized]);
    notifyListeners();
  }

  void updateGeneralTag(int index, String rawTag) {
    final updated = _updateTagInList(_draft.generalTags, index, rawTag);
    if (updated == null) return;
    _draft = _draft.copyWith(generalTags: updated);
    notifyListeners();
  }

  void updateArtistTag(int index, String rawTag) {
    final updated = _updateTagInList(_draft.artistTags, index, rawTag);
    if (updated == null) return;
    _draft = _draft.copyWith(artistTags: updated);
    notifyListeners();
  }

  List<String>? _updateTagInList(List<String> tags, int index, String rawTag) {
    if (index < 0 || index >= tags.length) return null;
    final normalized = rawTag.trim();
    if (normalized.isEmpty) {
      return [...tags]..removeAt(index);
    }
    if (tags[index] == normalized) return null;

    final updated = [...tags];
    if (updated.contains(normalized)) {
      updated.removeAt(index);
    } else {
      updated[index] = normalized;
    }
    return updated;
  }

  void removeGeneralTag(int index) {
    if (index < 0 || index >= _draft.generalTags.length) return;
    final updated = [..._draft.generalTags]..removeAt(index);
    _draft = _draft.copyWith(generalTags: updated);
    notifyListeners();
  }

  void addContentiousTag(String rawTag) {
    final normalized = rawTag.trim();
    if (normalized.isEmpty || _draft.contentiousTags.contains(normalized)) {
      return;
    }

    _draft = _draft.copyWith(
      contentiousTags: [..._draft.contentiousTags, normalized],
    );
    notifyListeners();
  }

  void updateContentiousTag(int index, String rawTag) {
    final updated = _updateTagInList(_draft.contentiousTags, index, rawTag);
    if (updated == null) return;
    _draft = _draft.copyWith(contentiousTags: updated);
    notifyListeners();
  }

  void removeContentiousTag(int index) {
    if (index < 0 || index >= _draft.contentiousTags.length) return;
    final updated = [..._draft.contentiousTags]..removeAt(index);
    _draft = _draft.copyWith(contentiousTags: updated);
    notifyListeners();
  }

  static const int maxSourceUrls = 10;

  void addSourceUrl(String rawUrl) {
    final normalized = rawUrl.trim();
    if (normalized.isEmpty) return;
    if (_draft.sourceUrls.length >= maxSourceUrls) return;
    if (_draft.sourceUrls.contains(normalized)) return;

    _draft = _draft.copyWith(sourceUrls: [..._draft.sourceUrls, normalized]);
    notifyListeners();
  }

  void updateSourceUrl(int index, String rawUrl) {
    final updated = _updateTagInList(_draft.sourceUrls, index, rawUrl);
    if (updated == null) return;
    _draft = _draft.copyWith(sourceUrls: updated);
    notifyListeners();
  }

  void removeSourceUrl(int index) {
    if (index < 0 || index >= _draft.sourceUrls.length) return;
    final updated = [..._draft.sourceUrls]..removeAt(index);
    _draft = _draft.copyWith(sourceUrls: updated);
    notifyListeners();
  }

  void setNoAvailableSource(bool value) {
    _draft = _draft.copyWith(noAvailableSource: value);
    notifyListeners();
  }

  void addArtistTag(String rawTag) {
    final normalized = rawTag.trim();
    if (normalized.isEmpty) return;
    if (_draft.artistTags.contains(normalized)) return;

    _draft = _draft.copyWith(artistTags: [..._draft.artistTags, normalized]);
    notifyListeners();
  }

  void removeArtistTag(int index) {
    if (index < 0 || index >= _draft.artistTags.length) return;
    final updated = [..._draft.artistTags]..removeAt(index);
    _draft = _draft.copyWith(artistTags: updated);
    notifyListeners();
  }

  void setDescription(String description) {
    _draft = _draft.copyWith(description: description);
    notifyListeners();
  }

  void setParentId(String parentId) {
    _draft = _draft.copyWith(parentId: parentId);
    notifyListeners();
  }

  void setUseFirstAsParent(bool value) {
    _draft = _draft.copyWith(useFirstAsParent: value);
    notifyListeners();
  }

  void goToStep(UploadStep step) {
    _currentStep = step;
    _errorMessage = null;
    notifyListeners();
  }

  void nextStep() {
    switch (_currentStep) {
      case UploadStep.selectMedia:
        if (canProceedFromMedia) {
          _currentStep = UploadStep.postDetails;
          notifyListeners();
        }
      case UploadStep.postDetails:
        if (canProceedFromDetails) {
          _currentStep = UploadStep.charactersAndSpecies;
          notifyListeners();
        }
      case UploadStep.charactersAndSpecies:
        if (canProceedFromCharacters) {
          _currentStep = UploadStep.postTags;
          notifyListeners();
        }
      case UploadStep.postTags:
        if (canProceedFromTags) {
          _currentStep = UploadStep.poolSetup;
          notifyListeners();
        }
      case UploadStep.poolSetup:
        if (canProceedFromPool) {
          _currentStep = UploadStep.reviewAndUpload;
          notifyListeners();
        }
      case UploadStep.reviewAndUpload:
        break;
    }
  }

  void previousStep() {
    switch (_currentStep) {
      case UploadStep.selectMedia:
        break;
      case UploadStep.postDetails:
        _currentStep = UploadStep.selectMedia;
        notifyListeners();
      case UploadStep.charactersAndSpecies:
        _currentStep = UploadStep.postDetails;
        notifyListeners();
      case UploadStep.postTags:
        _currentStep = UploadStep.charactersAndSpecies;
        notifyListeners();
      case UploadStep.poolSetup:
        _currentStep = UploadStep.postTags;
        notifyListeners();
      case UploadStep.reviewAndUpload:
        _currentStep = UploadStep.poolSetup;
        notifyListeners();
    }
  }

  Future<void> _waitForRateLimit() async {
    final last = _lastApiRequestAt;
    if (last != null && _minRequestInterval > Duration.zero) {
      while (true) {
        final elapsed = DateTime.now().difference(last);
        if (elapsed >= _minRequestInterval) break;
        await Future<void>.delayed(_minRequestInterval - elapsed);
      }
    }
    _lastApiRequestAt = DateTime.now();
  }

  static const Map<int, String> _statusDescriptions = <int, String>{
    400: '400 Bad Request: The requested feature (such as an IQDB query) is not available.',
    401: '401 Unauthorized: Your authorization is invalid. Ensure your username and API key are correct.',
    403: '403 Forbidden: Access denied. May indicate that your request lacks a User-Agent header.',
    404: '404 Not Found: Not found.',
    405: '405 Method Not Allowed: The request method you used is not allowed for the URL. Typically when you encounter this, switching between POST/PATCH/PUT will fix the issue.',
    406: '406 Not Acceptable: The requested format is not allowed. Everything except for the posts index only responds to HTML and JSON. Some routes only respond to one or the other.',
    410: '410 Gone: The requested resource is gone. This will typically be encountered when invalid pagination is attempted.',
    412: 'Error 412 Precondition Failed: Some condition failed. Typically, this means your upload is invalid, a duplicate, or you have reached your upload queue/limit. You can try again later after your posts have been reviewed/approved.',
    422: '422 Unprocessable Content: Something in your request body was invalid. Typically, this means you either forgot a parameter, or its format was invalid.',
    429: '429 Ratelimited: You are sending requests too fast. Back off for a little bit, and slow your rate of requests.',
    500: '500 Internal Server Error: Some unknown error occurred within e621.',
    502: '502 Bad Gateway: An issue happened when attempting to reach e621. Try again later.',
    503: '503 Service Unavailable: Server cannot currently handle the request or you have exceeded the request rate limit. Try again later or decrease your rate of requests.',
    520: '520 Unknown Error: Unexpected server response which violates protocol.',
    522: "522 Origin Connection Time-out: CloudFlare's attempt to connect to the e621 servers timed out.",
    524: '524 Origin Connection Time-out: A connection was established between CloudFlare and the e621 servers, but it timed out before an HTTP response was received.',
    525: '525 SSL Handshake Failed: The SSL handshake between CloudFlare and the e621 servers failed.',
  };

  String _formatUploadError(Object error) {
    if (error is E621ApiException && error.statusCode != null) {
      final description = _statusDescriptions[error.statusCode!];
      if (description != null) {
        final detail = error.message.trim();
        if (detail.isNotEmpty &&
            !detail.startsWith('Upload failed with status')) {
          return '$description ($detail)';
        }
        return description;
      }
    }
    return error.toString();
  }

  /// Submits the current single post or bulk batch through [UploadRepository].
  Future<void> submitUpload() async {
    if (_isUploading || _isApplyingPool) return;

    if (_draft.isBulk) {
      await _submitBulkUpload(retryFailedOnly: false);
      return;
    }

    _isUploading = true;
    _uploadProgress = null;
    _errorMessage = null;
    _poolErrorMessage = null;
    _completedPool = null;
    notifyListeners();

    try {
      await _waitForRateLimit();
      final result = await _uploadRepository.submitUpload(
        _draft,
        onProgress: (progress) {
          _uploadProgress = progress;
          notifyListeners();
        },
      );
      _uploadResult = result;

      if (_draft.poolDraft.mode != PoolActionMode.none) {
        _isApplyingPool = true;
        notifyListeners();
        await _applyPoolToPostIds([result.postId]);
      }

      if (_activeDraftId != null && _poolErrorMessage == null) {
        await _draftStorage.deleteDraft(_activeDraftId!);
        _activeDraftId = null;
      }
    } catch (error) {
      _errorMessage = _formatUploadError(error);
    } finally {
      _isUploading = false;
      _isApplyingPool = false;
      _uploadProgress = null;
      notifyListeners();
    }
  }

  /// Retries only failed items in the bulk batch and applies the pool if all succeed.
  Future<void> retryFailedBulkItems() async {
    if (_isUploading || _isApplyingPool || !_draft.isBulk) return;
    await _submitBulkUpload(retryFailedOnly: true);
  }

  /// Applies the configured pool action to all currently succeeded/duplicate posts.
  Future<void> applyPoolToSucceededPosts() async {
    if (_isUploading || _isApplyingPool) return;
    final postIds = _collectedBulkPostIds();
    if (postIds.isEmpty) return;

    _isApplyingPool = true;
    _poolErrorMessage = null;
    notifyListeners();

    try {
      await _applyPoolToPostIds(postIds);
      if (_poolErrorMessage == null &&
          _activeDraftId != null &&
          _draft.bulkItems.every((i) => i.isCompleted)) {
        await _draftStorage.deleteDraft(_activeDraftId!);
        _activeDraftId = null;
      }
    } finally {
      _isApplyingPool = false;
      notifyListeners();
    }
  }

  Future<void> _submitBulkUpload({required bool retryFailedOnly}) async {
    _isUploading = true;
    _errorMessage = null;
    _poolErrorMessage = null;
    if (!retryFailedOnly) {
      _completedPool = null;
    }
    notifyListeners();

    try {
      for (var i = 0; i < _draft.bulkItems.length; i++) {
        final item = _draft.bulkItems[i];
        final shouldUpload = retryFailedOnly
            ? item.uploadStatus == BulkItemUploadStatus.failed
            : !item.isCompleted;
        if (!shouldUpload) continue;

        _updateBulkItemAt(
          i,
          item.copyWith(
            uploadStatus: BulkItemUploadStatus.uploading,
            progress: 0,
            clearError: true,
          ),
        );

        await _waitForRateLimit();

        final firstPostId = _draft.bulkItems.first.result?.postId;
        final effectiveParentId = (_draft.useFirstAsParent)
            ? (i == 0 ? '' : (firstPostId?.toString() ?? ''))
            : _draft.parentId;

        final itemDraft = item.isRemote
            ? _draft.copyWith(
                sourceType: MediaSourceType.remoteUrl,
                mediaUrl: item.mediaUrl!,
                clearFile: true,
                rating: item.effectiveRating(_draft.rating),
                generalTags: [
                  ..._draft.generalTags,
                  for (final tag in item.additionalTags)
                    if (!_draft.generalTags.contains(tag)) tag,
                ],
                parentId: effectiveParentId,
                bulkItems: const [],
              )
            : _draft.copyWith(
                sourceType: MediaSourceType.localFile,
                fileName: item.fileName,
                filePath: item.filePath,
                fileBytes: item.fileBytes,
                thumbnailBytes: item.thumbnailBytes,
                fileSizeBytes: item.fileSizeBytes,
                mediaUrl: '',
                rating: item.effectiveRating(_draft.rating),
                generalTags: [
                  ..._draft.generalTags,
                  for (final tag in item.additionalTags)
                    if (!_draft.generalTags.contains(tag)) tag,
                ],
                parentId: effectiveParentId,
                bulkItems: const [],
              );

        try {
          final result = await _uploadRepository.submitUpload(
            itemDraft,
            onProgress: (progress) {
              final current = _draft.bulkItems[i];
              _updateBulkItemAt(i, current.copyWith(progress: progress));
            },
          );
          _updateBulkItemAt(
            i,
            _draft.bulkItems[i].copyWith(
              uploadStatus: result.isDuplicate
                  ? BulkItemUploadStatus.duplicate
                  : BulkItemUploadStatus.succeeded,
              progress: 1.0,
              result: result,
              clearError: true,
            ),
          );
        } catch (error) {
          _updateBulkItemAt(
            i,
            _draft.bulkItems[i].copyWith(
              uploadStatus: BulkItemUploadStatus.failed,
              clearProgress: true,
              errorMessage: _formatUploadError(error),
            ),
          );
        }
      }

      final allSucceeded = _draft.bulkItems.every((item) => item.isCompleted);
      final postIds = _collectedBulkPostIds();

      if (allSucceeded &&
          postIds.isNotEmpty &&
          _draft.poolDraft.mode != PoolActionMode.none &&
          _completedPool == null) {
        _isApplyingPool = true;
        notifyListeners();
        await _applyPoolToPostIds(postIds);
      }

      if (allSucceeded && _poolErrorMessage == null && _activeDraftId != null) {
        await _draftStorage.deleteDraft(_activeDraftId!);
        _activeDraftId = null;
      }
    } finally {
      _isUploading = false;
      _isApplyingPool = false;
      notifyListeners();
    }
  }

  List<int> _collectedBulkPostIds() {
    return [
      for (final item in _draft.bulkItems)
        if (item.isCompleted && item.result != null) item.result!.postId,
    ];
  }

  Future<void> _applyPoolToPostIds(List<int> newPostIds) async {
    final poolDraft = _draft.poolDraft;
    if (poolDraft.mode == PoolActionMode.none || newPostIds.isEmpty) return;

    try {
      if (poolDraft.mode == PoolActionMode.create) {
        await _waitForRateLimit();
        final created = await _uploadRepository.createPool(
          name: poolDraft.name,
          description: poolDraft.description,
          category: poolDraft.category,
        );
        await _waitForRateLimit();
        final updated = await _uploadRepository.updatePool(
          poolId: created.id,
          postIds: newPostIds,
        );
        _completedPool = updated.name == 'Pool #${created.id}'
            ? E621Pool(
                id: created.id,
                name: created.name,
                description: created.description,
                category: created.category,
                isActive: created.isActive,
                isLocked: created.isLocked,
                postIds: updated.postIds,
                postCount: updated.effectivePostCount,
              )
            : updated;
      } else if (poolDraft.mode == PoolActionMode.existing) {
        final targetId = poolDraft.existingPool?.id ?? poolDraft.existingPoolId;
        if (targetId == null) {
          throw StateError('No existing pool selected.');
        }
        await _waitForRateLimit();
        final latest = await _uploadRepository.getPool(targetId);
        final mergedIds = _mergePoolPostIds(
          existingIds: latest.postIds,
          newPostIds: newPostIds,
          slotTemplate: poolDraft.pendingSlotPostIds,
        );
        await _waitForRateLimit();
        final updated = await _uploadRepository.updatePool(
          poolId: targetId,
          postIds: mergedIds,
        );
        _completedPool = updated.name == 'Pool #$targetId'
            ? E621Pool(
                id: latest.id,
                name: latest.name,
                description: latest.description,
                category: latest.category,
                isActive: latest.isActive,
                isLocked: latest.isLocked,
                postIds: updated.postIds,
                postCount: updated.effectivePostCount,
              )
            : updated;
      }
    } catch (error) {
      _poolErrorMessage = error.toString();
    }
  }

  List<int> _mergePoolPostIds({
    required List<int> existingIds,
    required List<int> newPostIds,
    required List<int?> slotTemplate,
  }) {
    if (slotTemplate.isEmpty) {
      final merged = [...existingIds];
      for (final id in newPostIds) {
        if (!merged.contains(id)) {
          merged.add(id);
        }
      }
      return merged;
    }

    var newIndex = 0;
    final filledSlots = <int>[];
    for (final slot in slotTemplate) {
      if (slot != null) {
        filledSlots.add(slot);
      } else if (newIndex < newPostIds.length) {
        filledSlots.add(newPostIds[newIndex++]);
      }
    }
    while (newIndex < newPostIds.length) {
      filledSlots.add(newPostIds[newIndex++]);
    }

    final slotSet = filledSlots.toSet();
    final insertAt = existingIds.indexWhere(slotSet.contains);
    final result = <int>[];
    var inserted = false;

    for (var i = 0; i < existingIds.length; i++) {
      if (i == insertAt && !inserted) {
        for (final id in filledSlots) {
          if (!result.contains(id)) {
            result.add(id);
          }
        }
        inserted = true;
      }
      final id = existingIds[i];
      if (!slotSet.contains(id) && !result.contains(id)) {
        result.add(id);
      }
    }

    if (!inserted) {
      for (final id in filledSlots) {
        if (!result.contains(id)) {
          result.add(id);
        }
      }
    }

    return result;
  }

  void _updateBulkItemAt(int index, BulkMediaItem updated) {
    final list = [..._draft.bulkItems];
    if (index < 0 || index >= list.length) return;
    list[index] = updated;
    _draft = _draft.copyWith(bulkItems: list);
    notifyListeners();
  }

  /// Saves the current post state into `~/.upload621/drafts/`.
  Future<SavedUploadDraft> saveCurrentAsDraft() async {
    final id =
        _activeDraftId ??
        'draft_${DateTime.now().toUtc().millisecondsSinceEpoch}';
    _activeDraftId = id;
    final saved = SavedUploadDraft(
      id: id,
      savedAt: DateTime.now().toUtc(),
      draft: _draft,
    );
    await _draftStorage.saveDraft(saved);
    return saved;
  }

  /// Saves failed/uncompleted items (or the current single upload) as a
  /// "Retry Later" draft so the user can retry after an upload error.
  Future<SavedUploadDraft> saveFailedAsDraft() async {
    final id =
        _activeDraftId ??
        'draft_${DateTime.now().toUtc().millisecondsSinceEpoch}';
    _activeDraftId = id;

    if (!_draft.isBulk) {
      final saved = SavedUploadDraft(
        id: id,
        savedAt: DateTime.now().toUtc(),
        draft: _draft,
        isRetryLater: true,
      );
      await _draftStorage.saveDraft(saved);
      return saved;
    }

    final succeededPostIds = _collectedBulkPostIds();
    final slotPostIds = [
      for (final item in _draft.bulkItems)
        item.isCompleted ? item.result?.postId : null,
    ];
    if (succeededPostIds.isNotEmpty &&
        _draft.poolDraft.mode != PoolActionMode.none &&
        _completedPool == null) {
      await _applyPoolToPostIds(succeededPostIds);
    }

    final remainingItems = [
      for (final item in _draft.bulkItems)
        if (!item.isCompleted)
          item.copyWith(
            uploadStatus: BulkItemUploadStatus.pending,
            clearProgress: true,
            clearResult: true,
            clearError: true,
          ),
    ];

    var nextDraft = _draft;
    if (nextDraft.useFirstAsParent &&
        nextDraft.bulkItems.isNotEmpty &&
        nextDraft.bulkItems.first.isCompleted &&
        nextDraft.bulkItems.first.result != null) {
      nextDraft = nextDraft.copyWith(
        parentId: nextDraft.bulkItems.first.result!.postId.toString(),
        useFirstAsParent: false,
      );
    }

    if (remainingItems.length == 1) {
      final only = remainingItems.first;
      nextDraft = only.isRemote
          ? nextDraft.copyWith(
              sourceType: MediaSourceType.remoteUrl,
              mediaUrl: only.mediaUrl!,
              clearFile: true,
              rating: only.effectiveRating(nextDraft.rating),
              generalTags: [
                ...nextDraft.generalTags,
                for (final tag in only.additionalTags)
                  if (!nextDraft.generalTags.contains(tag)) tag,
              ],
              bulkItems: const [],
            )
          : nextDraft.copyWith(
              sourceType: MediaSourceType.localFile,
              fileName: only.fileName,
              filePath: only.filePath,
              fileBytes: only.fileBytes,
              thumbnailBytes: only.thumbnailBytes,
              fileSizeBytes: only.fileSizeBytes,
              rating: only.effectiveRating(nextDraft.rating),
              generalTags: [
                ...nextDraft.generalTags,
                for (final tag in only.additionalTags)
                  if (!nextDraft.generalTags.contains(tag)) tag,
              ],
              bulkItems: const [],
            );
    } else if (remainingItems.isNotEmpty) {
      nextDraft = nextDraft.copyWith(bulkItems: remainingItems);
    }

    if (_completedPool != null) {
      nextDraft = nextDraft.copyWith(
        poolDraft: PoolDraft(
          mode: PoolActionMode.existing,
          existingPoolId: _completedPool!.id,
          existingPool: _completedPool,
          pendingSlotPostIds: slotPostIds,
        ),
      );
    } else if (nextDraft.poolDraft.mode == PoolActionMode.existing) {
      nextDraft = nextDraft.copyWith(
        poolDraft: nextDraft.poolDraft.copyWith(
          pendingSlotPostIds: slotPostIds,
        ),
      );
    }

    final saved = SavedUploadDraft(
      id: id,
      savedAt: DateTime.now().toUtc(),
      draft: nextDraft,
      isRetryLater: true,
    );
    await _draftStorage.saveDraft(saved);
    return saved;
  }

  /// Loads all saved drafts from `~/.upload621/drafts/`, newest first.
  Future<List<SavedUploadDraft>> loadSavedDrafts() =>
      _draftStorage.loadDrafts();

  /// Deletes a saved draft by [id].
  Future<void> deleteSavedDraft(String id) async {
    await _draftStorage.deleteDraft(id);
    if (_activeDraftId == id) {
      _activeDraftId = null;
    }
  }

  /// Restores [saved] and navigates to Review & Upload (for retry-later drafts)
  /// or Post Info (for regular drafts), checking for any missing local files.
  Future<void> resumeDraft(SavedUploadDraft saved) async {
    var restored = saved.draft;
    final missing = <String>[];

    if (restored.sourceType == MediaSourceType.localFile &&
        restored.bulkItems.isEmpty &&
        restored.filePath != null &&
        restored.filePath!.isNotEmpty) {
      try {
        final file = File(restored.filePath!);
        if (!await file.exists()) {
          missing.add(restored.fileName ?? restored.filePath!);
        } else if (restored.fileBytes == null) {
          final format = AllowedMediaFormats.matchFilenameOrUrl(
            restored.fileName ?? restored.filePath!,
          );
          if (format != null && !format.isVideo) {
            restored = restored.copyWith(fileBytes: await file.readAsBytes());
          }
        }
      } catch (_) {
        missing.add(restored.fileName ?? restored.filePath!);
      }
    }

    if (restored.bulkItems.isNotEmpty) {
      final hydratedBulk = <BulkMediaItem>[];
      for (final item in restored.bulkItems) {
        var nextItem = item;
        if (!item.isRemote &&
            item.filePath != null &&
            item.filePath!.isNotEmpty) {
          try {
            final file = File(item.filePath!);
            if (!await file.exists()) {
              missing.add(item.fileName);
              nextItem = item.copyWith(
                errorMessage: 'File not found on disk: ${item.filePath}',
              );
            } else if (item.fileBytes == null) {
              final format = AllowedMediaFormats.matchFilenameOrUrl(
                item.fileName,
              );
              if (format != null && !format.isVideo) {
                nextItem = item.copyWith(fileBytes: await file.readAsBytes());
              }
            }
          } catch (_) {
            missing.add(item.fileName);
          }
        }
        hydratedBulk.add(nextItem);
      }
      restored = restored.copyWith(bulkItems: hydratedBulk);
    }

    if (restored.poolDraft.mode == PoolActionMode.existing &&
        restored.poolDraft.existingPool == null &&
        restored.poolDraft.existingPoolId != null) {
      try {
        final pool = await _uploadRepository.getPool(
          restored.poolDraft.existingPoolId!,
        );
        restored = restored.copyWith(
          poolDraft: restored.poolDraft.copyWith(existingPool: pool),
        );
      } catch (_) {}
    }

    _activeDraftId = saved.id;
    _draft = restored;
    _missingDraftFiles = missing;
    _currentStep = saved.isRetryLater
        ? UploadStep.reviewAndUpload
        : UploadStep.postDetails;
    _isUploading = false;
    _isApplyingPool = false;
    _uploadProgress = null;
    _uploadResult = null;
    _completedPool = null;
    _poolErrorMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Resets the wizard so the user can start a fresh upload.
  void resetFlow() {
    _activeDraftId = null;
    _draft = const UploadDraft();
    _missingDraftFiles = const [];
    _currentStep = UploadStep.selectMedia;
    _isUploading = false;
    _isApplyingPool = false;
    _uploadProgress = null;
    _uploadResult = null;
    _completedPool = null;
    _poolErrorMessage = null;
    _errorMessage = null;
    notifyListeners();
  }

  void _clearResultAndError() {
    _uploadResult = null;
    _completedPool = null;
    _poolErrorMessage = null;
    _errorMessage = null;
    _missingDraftFiles = const [];
  }
}
