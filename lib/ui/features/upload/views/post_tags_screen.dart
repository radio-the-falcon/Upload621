import 'package:flutter/material.dart';

import 'package:upload621/domain/models/upload_draft.dart';
import 'package:upload621/ui/core/widgets/media_preview_layout.dart';
import 'package:upload621/ui/core/widgets/media_thumbnail_card.dart';
import 'package:upload621/ui/core/widgets/space_separated_tag_list_box.dart';
import 'package:upload621/ui/core/widgets/tag_progress_bar.dart';

import '../view_models/upload_flow_view_model.dart';

/// Step 4: Collects general tags and optional contentious content tags.
class PostTagsScreen extends StatelessWidget {
  const PostTagsScreen({super.key, required this.viewModel});

  final UploadFlowViewModel viewModel;

  Future<void> _showItemTagsDialog(BuildContext context, int index) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            final items = viewModel.draft.bulkItems;
            if (index < 0 || index >= items.length) {
              return const SizedBox.shrink();
            }
            final item = items[index];
            return AlertDialog(
              title: Text('#${index + 1} · ${item.fileName}'),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 220,
                        child: MediaThumbnailCard(
                          draft: UploadDraft(
                            sourceType:
                                item.mediaUrl != null &&
                                    item.mediaUrl!.trim().isNotEmpty
                                ? MediaSourceType.remoteUrl
                                : MediaSourceType.localFile,
                            mediaUrl: item.mediaUrl ?? '',
                            fileName: item.fileName,
                            filePath: item.filePath,
                            fileBytes: item.fileBytes,
                            thumbnailBytes: item.thumbnailBytes,
                            fileSizeBytes: item.fileSizeBytes,
                          ),
                          width: double.infinity,
                          height: 220,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Additional Item-Specific Tags (${item.additionalTags.length})',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      SpaceSeparatedTagListBox(
                        tags: item.additionalTags,
                        onAddTag: (tag) => viewModel.addBulkItemTag(index, tag),
                        onUpdateTag: (tagIdx, tag) =>
                            viewModel.updateBulkItemTag(index, tagIdx, tag),
                        onRemoveTag: (tagIdx) =>
                            viewModel.removeBulkItemTag(index, tagIdx),
                        onSearchTags: (query) => viewModel.searchTags(query),
                        hintText: 'Add tags specific to this image...',
                        entryIcon: Icons.tag,
                        inputIcon: Icons.add,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = viewModel.draft;
    final totalTags = draft.countedTagCount;
    final earlierTagCount = (totalTags - draft.generalTags.length).clamp(
      0,
      totalTags,
    );
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Expanded(
          child: MediaPreviewLayout(
            draft: draft,
            title: 'Tags',
            subtitle: draft.isBulk
                ? 'Tag what applies to all images, or click a thumbnail to add image-specific tags.'
                : 'Tag what is happening in the image. Press Space or Enter after each tag to add a new line.',
            showBulkAdditionalTagCount: true,
            onBulkItemTap: (index) => _showItemTagsDialog(context, index),
            children: [
              Text(
                'General Tags (${draft.generalTags.length})',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              SpaceSeparatedTagListBox(
                tags: draft.generalTags,
                onAddTag: viewModel.addGeneralTag,
                onUpdateTag: viewModel.updateGeneralTag,
                onRemoveTag: viewModel.removeGeneralTag,
                onSearchTags: (query) =>
                    viewModel.searchTags(query, categories: const [0, 7, 8]),
                hintText: 'Type a tag and press Space to add...',
                entryIcon: Icons.tag,
                inputIcon: Icons.add,
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: colorScheme.secondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Contentious Content (${draft.contentiousTags.length})',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Fetishes or subjects that other users may find extreme or objectionable. '
                        'These allow users to find or blacklist content with ease. '
                        'Make sure that you are tagging these upon initial upload.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SpaceSeparatedTagListBox(
                        tags: draft.contentiousTags,
                        onAddTag: viewModel.addContentiousTag,
                        onUpdateTag: viewModel.updateContentiousTag,
                        onRemoveTag: viewModel.removeContentiousTag,
                        onSearchTags: (query) =>
                            viewModel.searchTags(query, categories: const [0]),
                        hintText: 'Type contentious tag and press Space...',
                        entryIcon: Icons.warning_amber_rounded,
                        inputIcon: Icons.add,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TagProgressBar(
                  tagCount: totalTags,
                  minimumRequired: UploadFlowViewModel.minimumTagCount,
                  detailsTagCount: earlierTagCount,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: viewModel.previousStep,
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Back'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: viewModel.canProceedFromTags
                            ? viewModel.nextStep
                            : null,
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Next'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
