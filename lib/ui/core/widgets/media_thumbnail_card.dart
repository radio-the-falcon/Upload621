import 'package:flutter/material.dart';

import 'package:upload621/domain/models/allowed_media_formats.dart';
import 'package:upload621/domain/models/upload_draft.dart';
import 'package:upload621/ui/core/widgets/video_first_frame_preview.dart';

/// Compact or expanded preview of the selected media for reference while tagging.
class MediaThumbnailCard extends StatelessWidget {
  const MediaThumbnailCard({
    super.key,
    required this.draft,
    this.width = 160,
    this.height = 160,
    this.fit = BoxFit.cover,
  });

  final UploadDraft draft;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: width,
        height: height,
        child: switch (draft.sourceType) {
          MediaSourceType.localFile => _buildLocal(context, colorScheme),
          MediaSourceType.remoteUrl => _buildRemote(context, colorScheme),
          MediaSourceType.none => Center(
            child: Icon(
              Icons.image_not_supported_outlined,
              color: colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        },
      ),
    );
  }

  Widget _buildLocal(BuildContext context, ColorScheme colorScheme) {
    final previewBytes = draft.fileBytes ?? draft.thumbnailBytes;
    if (previewBytes != null) {
      return Image.memory(previewBytes, fit: fit);
    }

    final fileName = draft.fileName ?? 'File';
    final format = AllowedMediaFormats.matchFilenameOrUrl(fileName);
    final fallback = Container(
      padding: const EdgeInsets.all(10),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            format?.isVideo == true
                ? Icons.movie_outlined
                : Icons.insert_drive_file_outlined,
            size: 32,
            color: colorScheme.primary,
          ),
          const SizedBox(height: 6),
          Text(
            fileName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );

    if (format?.isVideo == true &&
        draft.filePath != null &&
        draft.filePath!.isNotEmpty) {
      return VideoFirstFramePreview(
        filePath: draft.filePath,
        fit: fit,
        fallback: fallback,
      );
    }

    return fallback;
  }

  Widget _buildRemote(BuildContext context, ColorScheme colorScheme) {
    final url = draft.mediaUrl.trim();
    final format = AllowedMediaFormats.matchFilenameOrUrl(url);
    if (format?.isVideo == true) {
      return VideoFirstFramePreview(
        mediaUrl: url,
        fit: fit,
        fallback: Center(
          child: Icon(Icons.movie_outlined, color: colorScheme.primary),
        ),
      );
    }

    return Image.network(
      url,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        final format = AllowedMediaFormats.matchFilenameOrUrl(draft.mediaUrl);
        return Center(
          child: Icon(
            format?.isVideo == true
                ? Icons.movie_outlined
                : Icons.broken_image_outlined,
            color: format?.isVideo == true
                ? colorScheme.primary
                : colorScheme.secondary,
          ),
        );
      },
    );
  }
}
