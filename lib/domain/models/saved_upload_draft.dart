import 'dart:convert';

import 'bulk_media_item.dart';
import 'character_options.dart';
import 'e621_pool.dart';
import 'post_rating.dart';
import 'upload_draft.dart';

/// A persisted upload draft stored in `~/.upload621/drafts/`.
class SavedUploadDraft {
  const SavedUploadDraft({
    required this.id,
    required this.savedAt,
    required this.draft,
    this.isRetryLater = false,
  });

  final String id;
  final DateTime savedAt;
  final UploadDraft draft;
  final bool isRetryLater;

  String get displayTitle {
    if (draft.isBulk) {
      final first = draft.bulkItems.first.fileName;
      return '${draft.bulkItems.length} files ($first, ...)';
    }
    return switch (draft.sourceType) {
      MediaSourceType.localFile => draft.fileName ?? 'Local file',
      MediaSourceType.remoteUrl =>
        draft.mediaUrl.trim().isEmpty ? 'Remote URL' : draft.mediaUrl.trim(),
      MediaSourceType.none => 'Untitled draft (no media)',
    };
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'saved_at': savedAt.toUtc().toIso8601String(),
    'is_retry_later': isRetryLater,
    'draft': _draftToJson(draft),
  };

  factory SavedUploadDraft.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final savedAtRaw = json['saved_at']?.toString();
    final savedAt =
        (savedAtRaw != null ? DateTime.tryParse(savedAtRaw) : null) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final rawDraft = json['draft'];
    final draft = rawDraft is Map<String, dynamic>
        ? _draftFromJson(rawDraft)
        : const UploadDraft();

    return SavedUploadDraft(
      id: id,
      savedAt: savedAt,
      draft: draft,
      isRetryLater: json['is_retry_later'] == true,
    );
  }

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  static Map<String, dynamic> _draftToJson(UploadDraft draft) {
    return <String, dynamic>{
      'source_type': draft.sourceType.name,
      'file_path': draft.filePath,
      'file_name': draft.fileName,
      'file_size_bytes': draft.fileSizeBytes,
      'media_url': draft.mediaUrl,
      'rating': draft.rating.code,
      'artist_tags': draft.artistTags,
      'selected_sexes': [for (final s in draft.selectedSexes) s.tag],
      'selected_sex_combinations': draft.selectedSexCombinations.toList(),
      'selected_character_counts': [
        for (final c in draft.selectedCharacterCounts) c.tag,
      ],
      'character_names': draft.characterNames,
      'selected_body_types': [for (final b in draft.selectedBodyTypes) b.tag],
      'species_tags': draft.speciesTags,
      'general_tags': draft.generalTags,
      'contentious_tags': draft.contentiousTags,
      'source_urls': draft.sourceUrls,
      'no_available_source': draft.noAvailableSource,
      'description': draft.description,
      'parent_id': draft.parentId,
      'use_first_as_parent': draft.useFirstAsParent,
      if (draft.bulkItems.isNotEmpty)
        'bulk_items': [
          for (final item in draft.bulkItems)
            <String, dynamic>{
              'id': item.id,
              'file_name': item.fileName,
              'file_path': item.filePath,
              'file_size_bytes': item.fileSizeBytes,
              if (item.mediaUrl != null) 'media_url': item.mediaUrl,
              if (item.ratingOverride != null)
                'rating_override': item.ratingOverride!.code,
              if (item.additionalTags.isNotEmpty)
                'additional_tags': item.additionalTags,
            },
        ],
      if (draft.poolDraft.mode != PoolActionMode.none)
        'pool_draft': <String, dynamic>{
          'mode': draft.poolDraft.mode.name,
          'name': draft.poolDraft.name,
          'description': draft.poolDraft.description,
          'category': draft.poolDraft.category.apiValue,
          'existing_pool_id':
              draft.poolDraft.existingPool?.id ??
              draft.poolDraft.existingPoolId,
          if (draft.poolDraft.pendingSlotPostIds.isNotEmpty)
            'pending_slot_post_ids': draft.poolDraft.pendingSlotPostIds,
        },
    };
  }

  static UploadDraft _draftFromJson(Map<String, dynamic> json) {
    final sourceTypeName = json['source_type']?.toString();
    final sourceType = MediaSourceType.values.firstWhere(
      (e) => e.name == sourceTypeName,
      orElse: () => MediaSourceType.none,
    );

    final ratingCode = json['rating']?.toString();
    final rating = PostRating.values.firstWhere(
      (r) => r.code == ratingCode,
      orElse: () => PostRating.safe,
    );

    final sexTags = _stringList(json['selected_sexes']).toSet();
    final selectedSexes = CharacterSex.values
        .where((s) => sexTags.contains(s.tag))
        .toSet();

    final countTags = _stringList(json['selected_character_counts']).toSet();
    final selectedCounts = CharacterCount.values
        .where((c) => countTags.contains(c.tag))
        .toSet();

    final bodyTags = _stringList(json['selected_body_types']).toSet();
    final selectedBodyTypes = BodyType.values
        .where((b) => bodyTags.contains(b.tag))
        .toSet();

    final rawBulk = json['bulk_items'];
    final bulkItems = <BulkMediaItem>[
      if (rawBulk is List)
        for (final item in rawBulk)
          if (item is Map<String, dynamic>)
            BulkMediaItem(
              id: item['id']?.toString() ?? '',
              fileName: item['file_name']?.toString() ?? 'file',
              filePath: item['file_path'] as String?,
              fileSizeBytes: (item['file_size_bytes'] as num?)?.toInt(),
              mediaUrl: item['media_url'] as String?,
              ratingOverride: item['rating_override'] != null
                  ? PostRating.values.firstWhere(
                      (r) => r.code == item['rating_override'].toString(),
                      orElse: () => rating,
                    )
                  : null,
              additionalTags: _stringList(item['additional_tags']),
            ),
    ];

    final rawPool = json['pool_draft'];
    var poolDraft = const PoolDraft();
    if (rawPool is Map<String, dynamic>) {
      final modeName = rawPool['mode']?.toString();
      final mode = PoolActionMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => PoolActionMode.none,
      );
      final rawSlots = rawPool['pending_slot_post_ids'];
      final pendingSlots = <int?>[
        if (rawSlots is List)
          for (final s in rawSlots)
            s == null
                ? null
                : (s is num ? s.toInt() : int.tryParse(s.toString())),
      ];
      poolDraft = PoolDraft(
        mode: mode,
        name: rawPool['name']?.toString() ?? '',
        description: rawPool['description']?.toString() ?? '',
        category: PoolCategory.fromApiValue(rawPool['category']?.toString()),
        existingPoolId: (rawPool['existing_pool_id'] as num?)?.toInt(),
        pendingSlotPostIds: pendingSlots,
      );
    }

    return UploadDraft(
      sourceType: sourceType,
      filePath: json['file_path'] as String?,
      fileName: json['file_name'] as String?,
      fileSizeBytes: json['file_size_bytes'] as int?,
      mediaUrl: json['media_url']?.toString() ?? '',
      rating: rating,
      artistTags: _stringList(json['artist_tags']),
      selectedSexes: selectedSexes,
      selectedSexCombinations: _stringList(json['selected_sex_combinations'])
          .toSet(),
      selectedCharacterCounts: selectedCounts,
      characterNames: _stringList(json['character_names']),
      selectedBodyTypes: selectedBodyTypes,
      speciesTags: _stringList(json['species_tags']),
      generalTags: _stringList(json['general_tags']),
      contentiousTags: _stringList(json['contentious_tags']),
      sourceUrls: _stringList(json['source_urls']),
      noAvailableSource: json['no_available_source'] == true,
      description: json['description']?.toString() ?? '',
      parentId: json['parent_id']?.toString() ?? '',
      useFirstAsParent: json['use_first_as_parent'] == true,
      bulkItems: bulkItems,
      poolDraft: poolDraft,
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item != null) item.toString(),
    ];
  }
}
