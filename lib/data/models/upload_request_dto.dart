import 'dart:typed_data';

import '../../domain/models/upload_draft.dart';

/// Data transfer object matching the e621 `/uploads.json` request payload.
///
/// This is prepared for future backend integration so the UI and repository
/// layers already map to the expected API fields.
class UploadRequestDto {
  const UploadRequestDto({
    required this.tagString,
    required this.rating,
    required this.source,
    this.directUrl,
    this.filePath,
    this.fileName,
    this.fileBytes,
    this.description,
    this.parentId,
    this.asPending = true,
  });

  factory UploadRequestDto.fromDraft(
    UploadDraft draft, {
    bool asPending = true,
  }) {
    final isLocal = draft.sourceType == MediaSourceType.localFile;
    return UploadRequestDto(
      tagString: draft.allTags.join(' '),
      rating: draft.rating.code,
      source: draft.noAvailableSource
          ? ''
          : draft.sourceUrls.take(10).join('\n'),
      directUrl: draft.sourceType == MediaSourceType.remoteUrl
          ? draft.mediaUrl.trim()
          : null,
      filePath: isLocal ? draft.filePath : null,
      fileName: isLocal ? draft.fileName : null,
      fileBytes: isLocal ? draft.fileBytes : null,
      description: draft.description.trim().isEmpty
          ? null
          : draft.description.trim(),
      parentId: int.tryParse(draft.parentId.trim()),
      asPending: asPending,
    );
  }

  final String tagString;
  final String rating;
  final String source;
  final String? directUrl;
  final String? filePath;
  final String? fileName;
  final Uint8List? fileBytes;
  final String? description;
  final int? parentId;
  final bool asPending;

  /// Converts fields to the multipart/form-data field map expected by e621.
  ///
  /// Note: `upload[source]` is always included (even when blank) as required by
  /// the e621 `/uploads.json` endpoint.
  Map<String, String> toFormFields() {
    return <String, String>{
      'upload[tag_string]': tagString,
      'upload[rating]': rating,
      'upload[source]': source,
      'upload[direct_url]': ?directUrl,
      'upload[description]': ?description,
      if (parentId != null) 'upload[parent_id]': parentId.toString(),
      if (asPending) 'upload[as_pending]': 'true',
    };
  }
}

/// DTO for the JSON response returned by `POST /uploads.json` (HTTP 200 / 412).
class UploadResponseDto {
  const UploadResponseDto({
    required this.success,
    required this.postId,
    this.location,
    this.reason,
  });

  factory UploadResponseDto.fromJson(Map<String, dynamic> json) {
    return UploadResponseDto(
      success: json['success'] as bool? ?? false,
      postId: json['post_id'] as int? ?? 0,
      location: json['location'] as String?,
      reason: json['reason'] as String?,
    );
  }

  final bool success;
  final int postId;
  final String? location;
  final String? reason;

  bool get isDuplicate => reason == 'duplicate';
}
