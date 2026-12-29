import 'dart:typed_data';

import 'post_rating.dart';
import 'upload_result.dart';

/// Upload lifecycle status for an individual item in a bulk upload batch.
enum BulkItemUploadStatus { pending, uploading, succeeded, duplicate, failed }

/// Represents a single local media file in a bulk upload batch.
class BulkMediaItem {
  const BulkMediaItem({
    required this.id,
    required this.fileName,
    this.filePath,
    this.fileBytes,
    this.thumbnailBytes,
    this.fileSizeBytes,
    this.mediaUrl,
    this.ratingOverride,
    this.additionalTags = const [],
    this.uploadStatus = BulkItemUploadStatus.pending,
    this.progress,
    this.result,
    this.errorMessage,
  });

  final String id;
  final String fileName;
  final String? filePath;
  final Uint8List? fileBytes;
  final Uint8List? thumbnailBytes;
  final int? fileSizeBytes;
  final String? mediaUrl;
  final PostRating? ratingOverride;

  bool get isRemote => mediaUrl != null && mediaUrl!.trim().isNotEmpty;
  final List<String> additionalTags;
  final BulkItemUploadStatus uploadStatus;

  /// Returns [ratingOverride] if set, otherwise falls back to [batchRating].
  PostRating effectiveRating(PostRating batchRating) =>
      ratingOverride ?? batchRating;
  final double? progress;
  final UploadResult? result;
  final String? errorMessage;

  bool get isCompleted =>
      uploadStatus == BulkItemUploadStatus.succeeded ||
      uploadStatus == BulkItemUploadStatus.duplicate;

  BulkMediaItem copyWith({
    String? id,
    String? fileName,
    String? filePath,
    Uint8List? fileBytes,
    Uint8List? thumbnailBytes,
    int? fileSizeBytes,
    String? mediaUrl,
    PostRating? ratingOverride,
    bool clearRatingOverride = false,
    List<String>? additionalTags,
    BulkItemUploadStatus? uploadStatus,
    double? progress,
    bool clearProgress = false,
    UploadResult? result,
    bool clearResult = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BulkMediaItem(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      fileBytes: fileBytes ?? this.fileBytes,
      thumbnailBytes: thumbnailBytes ?? this.thumbnailBytes,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      ratingOverride: clearRatingOverride
          ? null
          : (ratingOverride ?? this.ratingOverride),
      additionalTags: additionalTags ?? this.additionalTags,
      uploadStatus: uploadStatus ?? this.uploadStatus,
      progress: clearProgress ? null : (progress ?? this.progress),
      result: clearResult ? null : (result ?? this.result),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Sorts [items] in natural numeric order by [BulkMediaItem.fileName]
/// (e.g. `page_2.png` before `page_10.png`).
List<BulkMediaItem> naturalSortMediaItems(List<BulkMediaItem> items) {
  final sorted = [...items];
  sorted.sort((a, b) => compareNaturalFilenames(a.fileName, b.fileName));
  return sorted;
}

final RegExp _chunkPattern = RegExp(r'(\d+|\D+)');

/// Compares two filenames using natural numeric ordering (case-insensitive).
int compareNaturalFilenames(String a, String b) {
  final chunksA = _chunkPattern.allMatches(a).map((m) => m.group(0)!).toList();
  final chunksB = _chunkPattern.allMatches(b).map((m) => m.group(0)!).toList();

  final minLen = chunksA.length < chunksB.length
      ? chunksA.length
      : chunksB.length;
  for (var i = 0; i < minLen; i++) {
    final partA = chunksA[i];
    final partB = chunksB[i];
    final numA = int.tryParse(partA);
    final numB = int.tryParse(partB);

    if (numA != null && numB != null) {
      final cmp = numA.compareTo(numB);
      if (cmp != 0) return cmp;
      // Tie-break differing zero-padding (e.g. "01" before "1") by length.
      final lenCmp = partA.length.compareTo(partB.length);
      if (lenCmp != 0) return lenCmp;
    } else {
      final cmp = partA.toLowerCase().compareTo(partB.toLowerCase());
      if (cmp != 0) return cmp;
    }
  }

  return chunksA.length.compareTo(chunksB.length);
}
