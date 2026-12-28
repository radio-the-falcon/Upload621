import 'package:flutter/material.dart';

import 'package:upload621/domain/models/allowed_media_formats.dart';
import 'package:upload621/domain/models/upload_draft.dart';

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
    if (draft.fileBytes != null) {
      return Image.memory(
        draft.fileBytes!,
        fit: fit,
      );
    }

    final fileName = draft.fileName ?? 'File';
    final format = AllowedMediaFormats.matchFilenameOrUrl(fileName);

    return Container(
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
  }

  Widget _buildRemote(BuildContext context, ColorScheme colorScheme) {
    return Image.network(
      draft.mediaUrl.trim(),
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
        return Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: colorScheme.secondary,
          ),
        );
      },
    );
  }
}
