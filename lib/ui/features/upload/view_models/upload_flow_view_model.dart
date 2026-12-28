import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:upload621/data/repositories/upload_repository.dart';
import 'package:upload621/data/services/draft_storage.dart';
import 'package:upload621/domain/models/allowed_media_formats.dart';
import 'package:upload621/domain/models/character_options.dart';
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
  }) : _uploadRepository = uploadRepository,
       _tagSearcher = tagSearcher,
       _draftStorage = draftStorage ?? DraftStorage();

  final UploadRepository _uploadRepository;
  final TagSearcher? _tagSearcher;
  final DraftStorage _draftStorage;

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

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  static const int minimumTagCount = 10;

  bool get isParentIdValid {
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

  /// Selects a local media file for upload.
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
    );
    _clearResultAndError();
    notifyListeners();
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
    );
    _clearResultAndError();
    notifyListeners();
  }

  /// Clears any selected file or pasted URL.
  void clearMedia() {
    _draft = _draft.copyWith(
      sourceType: MediaSourceType.none,
      mediaUrl: '',
      clearFile: true,
    );
    _clearResultAndError();
    notifyListeners();
  }

  void setRating(PostRating rating) {
    _draft = _draft.copyWith(rating: rating);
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
      case UploadStep.reviewAndUpload:
        _currentStep = UploadStep.postTags;
        notifyListeners();
    }
  }

  /// Submits the current draft through [UploadRepository].
  Future<void> submitUpload() async {
    if (_isUploading) return;

    _isUploading = true;
    _uploadProgress = null;
    _errorMessage = null;
    notifyListeners();

    try {
      _uploadResult = await _uploadRepository.submitUpload(
        _draft,
        onProgress: (progress) {
          _uploadProgress = progress;
          notifyListeners();
        },
      );
      if (_uploadResult != null && _activeDraftId != null) {
        await _draftStorage.deleteDraft(_activeDraftId!);
        _activeDraftId = null;
      }
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isUploading = false;
      _uploadProgress = null;
      notifyListeners();
    }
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

  /// Restores [saved] and navigates directly to the Post Info screen.
  Future<void> resumeDraft(SavedUploadDraft saved) async {
    var restored = saved.draft;
    if (restored.sourceType == MediaSourceType.localFile &&
        restored.filePath != null &&
        restored.filePath!.isNotEmpty &&
        restored.fileBytes == null) {
      final format = AllowedMediaFormats.matchFilenameOrUrl(
        restored.fileName ?? restored.filePath!,
      );
      if (format != null && !format.isVideo) {
        try {
          final file = File(restored.filePath!);
          if (await file.exists()) {
            restored = restored.copyWith(fileBytes: await file.readAsBytes());
          }
        } catch (_) {}
      }
    }

    _activeDraftId = saved.id;
    _draft = restored;
    _currentStep = UploadStep.postDetails;
    _isUploading = false;
    _uploadProgress = null;
    _uploadResult = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Resets the wizard so the user can start a fresh upload.
  void resetFlow() {
    _activeDraftId = null;
    _draft = const UploadDraft();
    _currentStep = UploadStep.selectMedia;
    _isUploading = false;
    _uploadProgress = null;
    _uploadResult = null;
    _errorMessage = null;
    notifyListeners();
  }

  void _clearResultAndError() {
    _uploadResult = null;
    _errorMessage = null;
  }
}
