import 'package:flutter/material.dart';

import 'package:upload621/domain/models/bulk_media_item.dart';
import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/domain/models/upload_draft.dart';

import 'media_thumbnail_card.dart';

/// Responsive layout that keeps a persistent media preview alongside scrollable
/// form content on wide screens, or a compact header thumbnail on narrow ones.
class MediaPreviewLayout extends StatelessWidget {
  const MediaPreviewLayout({
    super.key,
    required this.draft,
    required this.title,
    required this.subtitle,
    required this.children,
    this.sideFooter,
    this.onBulkItemRatingChanged,
    this.onBulkItemTap,
    this.showBulkAdditionalTagCount = false,
  });

  final UploadDraft draft;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? sideFooter;
  final void Function(int index, PostRating rating)? onBulkItemRatingChanged;
  final void Function(int index)? onBulkItemTap;
  final bool showBulkAdditionalTagCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;

        final scrollableContent = SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isWide) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.72,
                                  ),
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (draft.isBulk)
                      _BulkMiniStrip(items: draft.bulkItems)
                    else
                      MediaThumbnailCard(draft: draft, width: 84, height: 84),
                  ],
                ),
                const SizedBox(height: 16),
              ] else ...[
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              ...children,
            ],
          ),
        );

        if (!isWide) {
          return scrollableContent;
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: scrollableContent),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 20, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: draft.isBulk
                          ? _BulkSidebarPreview(
                              items: draft.bulkItems,
                              batchRating: draft.rating,
                              onRatingChanged: onBulkItemRatingChanged,
                              onItemTap: onBulkItemTap,
                              showAdditionalTagCount:
                                  showBulkAdditionalTagCount,
                            )
                          : MediaThumbnailCard(
                              draft: draft,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.contain,
                            ),
                    ),
                    if (sideFooter != null) ...[
                      const SizedBox(height: 10),
                      sideFooter!,
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

UploadDraft _draftForBulkItem(BulkMediaItem item) {
  if (item.isRemote) {
    return UploadDraft(
      sourceType: MediaSourceType.remoteUrl,
      mediaUrl: item.mediaUrl!,
    );
  }
  return UploadDraft(
    sourceType: MediaSourceType.localFile,
    fileName: item.fileName,
    filePath: item.filePath,
    fileBytes: item.fileBytes,
    thumbnailBytes: item.thumbnailBytes,
    fileSizeBytes: item.fileSizeBytes,
  );
}

class _BulkSidebarPreview extends StatelessWidget {
  const _BulkSidebarPreview({
    required this.items,
    required this.batchRating,
    this.onRatingChanged,
    this.onItemTap,
    this.showAdditionalTagCount = false,
  });

  final List<BulkMediaItem> items;
  final PostRating batchRating;
  final void Function(int index, PostRating rating)? onRatingChanged;
  final void Function(int index)? onItemTap;
  final bool showAdditionalTagCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.collections_outlined,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Batch Preview (${items.length} files)',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: GridView.builder(
                itemCount: items.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return _HoverRatingThumbnail(
                    index: index,
                    item: item,
                    effectiveRating: item.effectiveRating(batchRating),
                    onRatingChanged: onRatingChanged == null
                        ? null
                        : (rating) => onRatingChanged!(index, rating),
                    onTap: onItemTap == null ? null : () => onItemTap!(index),
                    showAdditionalTagCount: showAdditionalTagCount,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _ratingBgColor(PostRating rating) => switch (rating) {
  PostRating.safe => Colors.green.shade700,
  PostRating.questionable => Colors.amber.shade700,
  PostRating.explicit => Colors.red.shade700,
};

Color _ratingFgColor(PostRating rating) =>
    rating == PostRating.questionable ? Colors.black : Colors.white;

class _HoverRatingThumbnail extends StatefulWidget {
  const _HoverRatingThumbnail({
    required this.index,
    required this.item,
    required this.effectiveRating,
    this.onRatingChanged,
    this.onTap,
    this.showAdditionalTagCount = false,
  });

  final int index;
  final BulkMediaItem item;
  final PostRating effectiveRating;
  final void Function(PostRating rating)? onRatingChanged;
  final VoidCallback? onTap;
  final bool showAdditionalTagCount;

  @override
  State<_HoverRatingThumbnail> createState() => _HoverRatingThumbnailState();
}

class _HoverRatingThumbnailState extends State<_HoverRatingThumbnail> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final activeRating = widget.effectiveRating;
    final colorScheme = Theme.of(context).colorScheme;
    final extraTagCount = widget.item.additionalTags.length;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MediaThumbnailCard(
              draft: _draftForBulkItem(widget.item),
              width: double.infinity,
              height: double.infinity,
            ),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '#${widget.index + 1}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (widget.onRatingChanged != null)
              Positioned(
                right: 12,
                top: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _ratingBgColor(activeRating),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    activeRating.code,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: _ratingFgColor(activeRating),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              )
            else if (widget.showAdditionalTagCount && extraTagCount > 0)
              Positioned(
                right: 12,
                top: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$extraTagCount',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            if (_isHovered && widget.onRatingChanged != null)
              Positioned(
                left: 10,
                right: 10,
                bottom: 12,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final rating in PostRating.values) ...[
                          if (rating != PostRating.safe)
                            const SizedBox(width: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(5),
                            onTap: () => widget.onRatingChanged!(rating),
                            child: Container(
                              width: 24,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: activeRating == rating
                                    ? _ratingBgColor(rating)
                                    : Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                rating.code,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: activeRating == rating
                                      ? _ratingFgColor(rating)
                                      : Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BulkMiniStrip extends StatelessWidget {
  const _BulkMiniStrip({required this.items});

  final List<BulkMediaItem> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 110,
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (context, index) {
          return MediaThumbnailCard(
            draft: _draftForBulkItem(items[index]),
            width: 48,
            height: 48,
          );
        },
      ),
    );
  }
}
