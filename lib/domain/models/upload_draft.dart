import 'dart:typed_data';

import 'bulk_media_item.dart';
import 'character_options.dart';
import 'e621_pool.dart';
import 'post_rating.dart';
import 'upload_whitelist.dart';

/// How the user supplied the media to upload.
enum MediaSourceType { none, localFile, remoteUrl }

/// Immutable draft representing all data collected across the upload flow.
class UploadDraft {
  const UploadDraft({
    this.sourceType = MediaSourceType.none,
    this.filePath,
    this.fileName,
    this.fileBytes,
    this.thumbnailBytes,
    this.fileSizeBytes,
    this.mediaUrl = '',
    this.rating = PostRating.safe,
    this.artistTags = const [],
    this.selectedSexes = const {},
    this.selectedSexCombinations = const {},
    this.selectedCharacterCounts = const {},
    this.characterNames = const [],
    this.selectedBodyTypes = const {},
    this.speciesTags = const [],
    this.generalTags = const [],
    this.contentiousTags = const [],
    this.sourceUrls = const [],
    this.noAvailableSource = false,
    this.description = '',
    this.parentId = '',
    this.useFirstAsParent = false,
    this.bulkItems = const [],
    this.poolDraft = const PoolDraft(),
  });

  final MediaSourceType sourceType;
  final String? filePath;
  final String? fileName;
  final Uint8List? fileBytes;
  final Uint8List? thumbnailBytes;
  final int? fileSizeBytes;
  final String mediaUrl;
  final PostRating rating;
  final List<String> artistTags;
  final Set<CharacterSex> selectedSexes;
  final Set<String> selectedSexCombinations;
  final Set<CharacterCount> selectedCharacterCounts;
  final List<String> characterNames;
  final Set<BodyType> selectedBodyTypes;
  final List<String> speciesTags;
  final List<String> generalTags;
  final List<String> contentiousTags;
  final List<String> sourceUrls;
  final bool noAvailableSource;
  final String description;
  final String parentId;
  final bool useFirstAsParent;
  final List<BulkMediaItem> bulkItems;
  final PoolDraft poolDraft;

  /// Whether this draft represents a multi-file bulk upload batch.
  bool get isBulk => bulkItems.length > 1;

  /// Whether the user has selected a valid local file, bulk batch, or URL.
  bool get hasMedia {
    if (bulkItems.isNotEmpty) {
      return bulkItems.every(
        (item) =>
            !item.isRemote || UploadWhitelist.matchUrl(item.mediaUrl!) != null,
      );
    }
    return switch (sourceType) {
      MediaSourceType.localFile =>
        (filePath != null && filePath!.isNotEmpty) || fileBytes != null,
      MediaSourceType.remoteUrl => UploadWhitelist.matchUrl(mediaUrl) != null,
      MediaSourceType.none => false,
    };
  }

  /// Whether the source requirement is satisfied.
  bool get hasValidSource => noAvailableSource || sourceUrls.isNotEmpty;

  /// Tags counted toward the minimum tag requirement (excludes contentious tags).
  List<String> get countedTags => {
    ...artistTags,
    for (final sex in selectedSexes) sex.tag,
    ...selectedSexCombinations,
    for (final count in selectedCharacterCounts) count.tag,
    ...characterNames,
    for (final bodyType in selectedBodyTypes) bodyType.tag,
    ...speciesTags,
    ...generalTags,
  }.toList(growable: false);

  /// Number of tags counted toward the progress bar and 10-tag minimum.
  int get countedTagCount => countedTags.length;

  /// Combined artist, character, species, general, and contentious tags.
  List<String> get allTags =>
      {...countedTags, ...contentiousTags}.toList(growable: false);

  /// Creates a copy of this draft with the given fields replaced.
  UploadDraft copyWith({
    MediaSourceType? sourceType,
    String? filePath,
    String? fileName,
    Uint8List? fileBytes,
    Uint8List? thumbnailBytes,
    int? fileSizeBytes,
    String? mediaUrl,
    PostRating? rating,
    List<String>? artistTags,
    Set<CharacterSex>? selectedSexes,
    Set<String>? selectedSexCombinations,
    Set<CharacterCount>? selectedCharacterCounts,
    List<String>? characterNames,
    Set<BodyType>? selectedBodyTypes,
    List<String>? speciesTags,
    List<String>? generalTags,
    List<String>? contentiousTags,
    List<String>? sourceUrls,
    bool? noAvailableSource,
    String? description,
    String? parentId,
    bool? useFirstAsParent,
    List<BulkMediaItem>? bulkItems,
    PoolDraft? poolDraft,
    bool clearFile = false,
  }) {
    return UploadDraft(
      sourceType: sourceType ?? this.sourceType,
      filePath: clearFile ? null : (filePath ?? this.filePath),
      fileName: clearFile ? null : (fileName ?? this.fileName),
      fileBytes: clearFile ? null : (fileBytes ?? this.fileBytes),
      thumbnailBytes: clearFile
          ? null
          : (thumbnailBytes ?? this.thumbnailBytes),
      fileSizeBytes: clearFile ? null : (fileSizeBytes ?? this.fileSizeBytes),
      mediaUrl: mediaUrl ?? this.mediaUrl,
      rating: rating ?? this.rating,
      artistTags: artistTags ?? this.artistTags,
      selectedSexes: selectedSexes ?? this.selectedSexes,
      selectedSexCombinations:
          selectedSexCombinations ?? this.selectedSexCombinations,
      selectedCharacterCounts:
          selectedCharacterCounts ?? this.selectedCharacterCounts,
      characterNames: characterNames ?? this.characterNames,
      selectedBodyTypes: selectedBodyTypes ?? this.selectedBodyTypes,
      speciesTags: speciesTags ?? this.speciesTags,
      generalTags: generalTags ?? this.generalTags,
      contentiousTags: contentiousTags ?? this.contentiousTags,
      sourceUrls: sourceUrls ?? this.sourceUrls,
      noAvailableSource: noAvailableSource ?? this.noAvailableSource,
      description: description ?? this.description,
      parentId: parentId ?? this.parentId,
      useFirstAsParent: useFirstAsParent ?? this.useFirstAsParent,
      bulkItems: bulkItems ?? this.bulkItems,
      poolDraft: poolDraft ?? this.poolDraft,
    );
  }
}
