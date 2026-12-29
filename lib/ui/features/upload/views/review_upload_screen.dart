import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:upload621/domain/models/allowed_media_formats.dart';
import 'package:upload621/domain/models/bulk_media_item.dart';
import 'package:upload621/domain/models/e621_pool.dart';
import 'package:upload621/domain/models/upload_draft.dart';
import 'package:upload621/domain/models/upload_result.dart';
import 'package:upload621/ui/core/widgets/confetti_overlay.dart';
import 'package:upload621/ui/core/widgets/media_preview_layout.dart';
import 'package:upload621/ui/features/auth/view_models/auth_view_model.dart';

import '../view_models/upload_flow_view_model.dart';

/// Step 3: Reviews the upload draft, triggers the upload, and links to the post.
class ReviewUploadScreen extends StatelessWidget {
  const ReviewUploadScreen({
    super.key,
    required this.viewModel,
    this.authViewModel,
  });

  final UploadFlowViewModel viewModel;
  final AuthViewModel? authViewModel;

  Future<void> _handleSubmit(
    BuildContext context,
    VoidCallback submitAction,
  ) async {
    final isAtLimit = authViewModel?.userProfile?.isUploadLimitReached ?? false;
    if (!isAtLimit) {
      submitAction();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('No Upload Slots Left'),
        content: const Text(
          'You have 0 upload slots left in the review queue. '
          'Please save this as a draft to upload later once a moderator '
          'has cleared your queue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await viewModel.saveCurrentAsDraft();
              viewModel.resetFlow();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Draft saved to ~/.upload621/drafts.'),
                ),
              );
            },
            child: const Text('Save as draft'),
          ),
        ],
      ),
    );
  }

  Future<void> _openInBrowser(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open browser. Link copied instead.'),
        ),
      );
      await Clipboard.setData(ClipboardData(text: url));
    }
  }

  Future<void> _copyLink(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post link copied to clipboard')),
      );
    }
  }

  Future<void> _saveForLater(BuildContext context) async {
    await viewModel.saveFailedAsDraft();
    viewModel.resetFlow();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Saved to drafts (~/.upload621/drafts) to retry later.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = viewModel.draft;
    final result = viewModel.uploadResult;
    final isUploading = viewModel.isUploading;
    final isApplyingPool = viewModel.isApplyingPool;
    final completedPool = viewModel.completedPool;
    final colorScheme = Theme.of(context).colorScheme;

    final isBulkComplete =
        draft.isBulk &&
        !isUploading &&
        !isApplyingPool &&
        draft.bulkItems.every((i) => i.isCompleted) &&
        (draft.poolDraft.mode == PoolActionMode.none || completedPool != null);
    final isSuccess = (result != null && !result.isDuplicate) || isBulkComplete;
    final hasAnyBulkStarted =
        draft.isBulk &&
        draft.bulkItems.any(
          (i) => i.uploadStatus != BulkItemUploadStatus.pending,
        );
    final failedCount = draft.bulkItems
        .where((i) => i.uploadStatus == BulkItemUploadStatus.failed)
        .length;
    final completedCount = draft.bulkItems.where((i) => i.isCompleted).length;

    return ConfettiBurstOverlay(
      trigger: isSuccess,
      child: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: MediaPreviewLayout(
                  draft: draft,
                  title: 'Ready to Upload',
                  subtitle:
                      'Review your post summary and press Upload to submit.',
                  children: [
                    _SummaryCard(draft: draft),
                    if (viewModel.errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Card(
                        color: colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                viewModel.errorMessage!,
                                style: TextStyle(
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                              if (!isUploading) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _saveForLater(context),
                                    icon: const Icon(
                                      Icons.save_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Save for Later'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (!draft.isBulk &&
                        viewModel.poolErrorMessage != null) ...[
                      const SizedBox(height: 16),
                      Card(
                        color: colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            'Pool error: ${viewModel.poolErrorMessage!}',
                            style: TextStyle(
                              color: colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (!draft.isBulk && (isUploading || isApplyingPool)) ...[
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              LinearProgressIndicator(
                                value: isApplyingPool
                                    ? null
                                    : viewModel.uploadProgress,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                isApplyingPool
                                    ? 'Updating pool on e621...'
                                    : viewModel.uploadProgress != null
                                    ? 'Uploading to e621 (${(viewModel.uploadProgress! * 100).round()}%)...'
                                    : 'Sending post data to remote...',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  child: result == null && !isBulkComplete
                      ? Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: isUploading || isApplyingPool
                                    ? null
                                    : viewModel.previousStep,
                                icon: const Icon(Icons.arrow_back),
                                label: const Text('Back'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            if (draft.isBulk &&
                                hasAnyBulkStarted &&
                                !isUploading &&
                                failedCount > 0) ...[
                              Expanded(
                                flex: 2,
                                child: FilledButton.icon(
                                  onPressed: isApplyingPool
                                      ? null
                                      : () => _handleSubmit(
                                          context,
                                          viewModel.retryFailedBulkItems,
                                        ),
                                  icon: const Icon(Icons.refresh),
                                  label: Text('Retry Failed ($failedCount)'),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 15,
                                    ),
                                  ),
                                ),
                              ),
                              if (completedCount > 0 &&
                                  draft.poolDraft.mode != PoolActionMode.none &&
                                  completedPool == null) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: FilledButton.tonalIcon(
                                    onPressed: isApplyingPool
                                        ? null
                                        : viewModel.applyPoolToSucceededPosts,
                                    icon: const Icon(Icons.playlist_add),
                                    label: Text(
                                      'Pool Succeeded ($completedCount)',
                                    ),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 15,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ] else
                              Expanded(
                                flex: 2,
                                child: FilledButton.icon(
                                  onPressed: isUploading || isApplyingPool
                                      ? null
                                      : () => _handleSubmit(
                                          context,
                                          viewModel.submitUpload,
                                        ),
                                  icon: const Icon(Icons.cloud_upload_outlined),
                                  label: Text(
                                    isUploading || isApplyingPool
                                        ? 'Uploading...'
                                        : draft.isBulk
                                        ? 'Upload ${draft.bulkItems.length} Posts'
                                        : 'Upload',
                                  ),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 15,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        )
                      : SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: viewModel.resetFlow,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Upload Another Post'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (draft.isBulk &&
              (isUploading || isApplyingPool || hasAnyBulkStarted))
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.58),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 540,
                        maxHeight: 580,
                      ),
                      child: _BulkUploadOverlayCard(
                        items: draft.bulkItems,
                        completedCount: completedCount,
                        failedCount: failedCount,
                        isUploading: isUploading,
                        isApplyingPool: isApplyingPool,
                        isBulkComplete: isBulkComplete,
                        poolDraft: draft.poolDraft,
                        completedPool: completedPool,
                        poolErrorMessage: viewModel.poolErrorMessage,
                        onOpenPost: (url) => _openInBrowser(context, url),
                        onOpenPool: completedPool == null
                            ? null
                            : () => _openInBrowser(
                                context,
                                'https://e621.net/pools/${completedPool.id}',
                              ),
                        onRetryFailed: () => _handleSubmit(
                          context,
                          viewModel.retryFailedBulkItems,
                        ),
                        onPoolSucceeded: viewModel.applyPoolToSucceededPosts,
                        onSaveForLater: () => _saveForLater(context),
                        onUploadAnother: viewModel.resetFlow,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (result != null)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.58),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: _ResultCard(
                        result: result,
                        pool: completedPool,
                        onOpenBrowser: () =>
                            _openInBrowser(context, result.postUrl),
                        onOpenPool: completedPool == null
                            ? null
                            : () => _openInBrowser(
                                context,
                                'https://e621.net/pools/${completedPool.id}',
                              ),
                        onCopyLink: () => _copyLink(context, result.postUrl),
                        onUploadAnother: viewModel.resetFlow,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.draft});

  final UploadDraft draft;

  @override
  Widget build(BuildContext context) {
    final sizeSuffix = draft.fileSizeBytes != null
        ? ' (${AllowedMediaFormats.formatBytes(draft.fileSizeBytes!)})'
        : '';
    final mediaLabel = draft.isBulk
        ? '${draft.bulkItems.length} files in sequence'
        : switch (draft.sourceType) {
            MediaSourceType.localFile =>
              '${draft.fileName ?? 'Local file'}$sizeSuffix',
            MediaSourceType.remoteUrl => draft.mediaUrl.trim(),
            MediaSourceType.none => 'None',
          };
    final poolLabel = switch (draft.poolDraft.mode) {
      PoolActionMode.none => 'None',
      PoolActionMode.create =>
        'Create "${draft.poolDraft.name.trim()}" (${draft.poolDraft.category.label})',
      PoolActionMode.existing =>
        'Add to ${draft.poolDraft.existingPool?.displayName ?? 'Pool'} (#${draft.poolDraft.existingPool?.id ?? draft.poolDraft.existingPoolId})',
    };

    final characterTags = [
      for (final sex in draft.selectedSexes) sex.label,
      ...draft.selectedSexCombinations,
      for (final count in draft.selectedCharacterCounts) count.label,
      ...draft.characterNames,
    ];

    final bodyAndSpeciesTags = [
      for (final bodyType in draft.selectedBodyTypes) bodyType.label,
      ...draft.speciesTags,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow(label: 'Media', value: mediaLabel),
            const Divider(height: 20),
            _DetailRow(label: 'Pool', value: poolLabel),
            const Divider(height: 20),
            _DetailRow(label: 'Rating', value: draft.rating.label),
            const Divider(height: 20),
            _DetailRow(
              label: 'Source',
              value: draft.noAvailableSource
                  ? 'No available source'
                  : draft.sourceUrls.join('\n'),
            ),
            if (draft.artistTags.isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(
                label: 'Artists & Contributors (${draft.artistTags.length})',
                value: draft.artistTags.join(' '),
              ),
            ],
            if (characterTags.isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(
                label: 'Characters (${characterTags.length})',
                value: characterTags.join(' '),
              ),
            ],
            if (bodyAndSpeciesTags.isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(
                label: 'Body Types & Species (${bodyAndSpeciesTags.length})',
                value: bodyAndSpeciesTags.join(' '),
              ),
            ],
            if (draft.generalTags.isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(
                label: 'General Tags (${draft.generalTags.length})',
                value: draft.generalTags.join(' '),
              ),
            ],
            if (draft.contentiousTags.isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(
                label: 'Contentious Content (${draft.contentiousTags.length})',
                value: draft.contentiousTags.join(' '),
              ),
            ],
            const Divider(height: 20),
            _DetailRow(
              label: 'All Tags to Submit (${draft.allTags.length})',
              value: draft.allTags.join(' '),
            ),
            if (draft.isBulk && draft.useFirstAsParent) ...[
              const Divider(height: 20),
              const _DetailRow(
                label: 'Parent ID',
                value: 'First image in batch (#1)',
              ),
            ] else if (draft.parentId.trim().isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(label: 'Parent ID', value: draft.parentId.trim()),
            ],
            if (draft.description.trim().isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(label: 'Description', value: draft.description.trim()),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    this.pool,
    required this.onOpenBrowser,
    this.onOpenPool,
    required this.onCopyLink,
    required this.onUploadAnother,
  });

  final UploadResult result;
  final E621Pool? pool;
  final VoidCallback onOpenBrowser;
  final VoidCallback? onOpenPool;
  final VoidCallback onCopyLink;
  final VoidCallback onUploadAnother;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 12,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  result.isDuplicate ? Icons.info_outline : Icons.check_circle,
                  size: 28,
                  color: result.isDuplicate
                      ? colorScheme.secondary
                      : colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.isDuplicate
                            ? 'Duplicate Post'
                            : 'Upload Complete',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        result.isDuplicate
                            ? 'Duplicate Post #${result.postId}'
                            : 'Post #${result.postId}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                if (result.isDuplicate)
                  Chip(
                    label: const Text('Already exists'),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide.none,
                    backgroundColor: colorScheme.secondary.withValues(
                      alpha: 0.18,
                    ),
                  )
                else if (result.isDummy)
                  Chip(
                    label: const Text('Dummy'),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide.none,
                    backgroundColor: colorScheme.secondary.withValues(
                      alpha: 0.18,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              result.isDuplicate
                  ? 'This post already exists on e621.'
                  : result.isDummy
                  ? 'Your post has been submitted (dummy preview mode).'
                  : 'Your post has been submitted as pending to e621.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: onOpenBrowser,
                      child: Text(
                        result.postUrl,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colorScheme.secondary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy post link',
                    onPressed: onCopyLink,
                    icon: const Icon(Icons.copy, size: 18),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onOpenBrowser,
              icon: const Icon(Icons.open_in_browser),
              label: const Text('View Post in Browser'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            if (pool != null && onOpenPool != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: onOpenPool,
                icon: const Icon(Icons.collections_bookmark_outlined),
                label: Text('View Pool #${pool!.id}'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onUploadAnother,
              icon: const Icon(Icons.refresh),
              label: const Text('Upload Another Post'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BulkUploadOverlayCard extends StatelessWidget {
  const _BulkUploadOverlayCard({
    required this.items,
    required this.completedCount,
    required this.failedCount,
    required this.isUploading,
    required this.isApplyingPool,
    required this.isBulkComplete,
    required this.poolDraft,
    required this.completedPool,
    required this.poolErrorMessage,
    required this.onOpenPost,
    required this.onOpenPool,
    required this.onRetryFailed,
    required this.onPoolSucceeded,
    required this.onSaveForLater,
    required this.onUploadAnother,
  });

  final List<BulkMediaItem> items;
  final int completedCount;
  final int failedCount;
  final bool isUploading;
  final bool isApplyingPool;
  final bool isBulkComplete;
  final PoolDraft poolDraft;
  final E621Pool? completedPool;
  final String? poolErrorMessage;
  final void Function(String url) onOpenPost;
  final VoidCallback? onOpenPool;
  final VoidCallback onRetryFailed;
  final VoidCallback onPoolSucceeded;
  final VoidCallback onSaveForLater;
  final VoidCallback onUploadAnother;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final title = isApplyingPool
        ? 'Updating Pool...'
        : isUploading
        ? 'Uploading Batch...'
        : isBulkComplete
        ? 'Batch Upload Complete'
        : 'Batch Upload Paused';

    return Card(
      elevation: 12,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (isUploading || isApplyingPool)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                else
                  Icon(
                    isBulkComplete ? Icons.check_circle : Icons.warning_amber,
                    size: 26,
                    color: isBulkComplete
                        ? colorScheme.primary
                        : colorScheme.error,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        isApplyingPool
                            ? 'Updating pool on e621...'
                            : '$completedCount of ${items.length} posts uploaded (max 2/sec)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: isApplyingPool
                  ? null
                  : items.isEmpty
                  ? 0
                  : completedCount / items.length,
            ),
            const SizedBox(height: 14),
            Flexible(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(10),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 10),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    return Row(
                      children: [
                        Text(
                          '#${i + 1}',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.fileName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (item.errorMessage != null)
                                Tooltip(
                                  message: item.errorMessage!,
                                  constraints: const BoxConstraints(
                                    maxWidth: 420,
                                  ),
                                  child: Text(
                                    item.errorMessage!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(color: colorScheme.error),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        switch (item.uploadStatus) {
                          BulkItemUploadStatus.pending => Icon(
                            Icons.schedule,
                            size: 18,
                            color: colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                          BulkItemUploadStatus.uploading => const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          BulkItemUploadStatus.succeeded ||
                          BulkItemUploadStatus.duplicate => TextButton.icon(
                            onPressed: item.result == null
                                ? null
                                : () => onOpenPost(item.result!.postUrl),
                            icon: Icon(
                              Icons.check_circle,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            label: Text('#${item.result?.postId ?? ''}'),
                          ),
                          BulkItemUploadStatus.failed => Tooltip(
                            message: item.errorMessage ?? 'Upload failed',
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Icon(
                              Icons.error_outline,
                              size: 18,
                              color: colorScheme.error,
                            ),
                          ),
                        },
                      ],
                    );
                  },
                ),
              ),
            ),
            if (poolErrorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                'Pool error: $poolErrorMessage',
                style: TextStyle(color: colorScheme.error),
              ),
            ],
            if (completedPool != null && onOpenPool != null) ...[
              const SizedBox(height: 12),
              _PoolSuccessCard(pool: completedPool!, onOpenPool: onOpenPool!),
            ],
            if (!isUploading && !isApplyingPool) ...[
              const SizedBox(height: 16),
              if (failedCount > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onRetryFailed,
                            icon: const Icon(Icons.refresh),
                            label: Text('Retry Failed ($failedCount)'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        if (completedCount > 0 &&
                            poolDraft.mode != PoolActionMode.none &&
                            completedPool == null) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: onPoolSucceeded,
                              icon: const Icon(Icons.playlist_add),
                              label: Text('Pool Succeeded ($completedCount)'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: onSaveForLater,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save for Later'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ],
                )
              else
                OutlinedButton.icon(
                  onPressed: onUploadAnother,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Upload Another Post'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PoolSuccessCard extends StatelessWidget {
  const _PoolSuccessCard({required this.pool, required this.onOpenPool});

  final E621Pool pool;
  final VoidCallback onOpenPool;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.primaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.collections_bookmark, color: colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pool Updated: ${pool.displayName} (#${pool.id})',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${pool.category.label} · ${pool.effectivePostCount} posts',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: onOpenPool,
              icon: const Icon(Icons.open_in_browser, size: 18),
              label: const Text('View Pool'),
            ),
          ],
        ),
      ),
    );
  }
}
