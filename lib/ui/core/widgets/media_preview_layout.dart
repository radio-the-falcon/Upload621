import 'package:flutter/material.dart';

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
  });

  final UploadDraft draft;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? sideFooter;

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
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.72),
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    MediaThumbnailCard(
                      draft: draft,
                      width: 84,
                      height: 84,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ] else ...[
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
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
                      child: MediaThumbnailCard(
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
