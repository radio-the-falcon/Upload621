import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:upload621/domain/models/allowed_media_formats.dart';
import 'package:upload621/domain/models/upload_draft.dart';
import 'package:upload621/domain/models/upload_result.dart';
import 'package:upload621/ui/core/widgets/media_preview_layout.dart';
import '../view_models/upload_flow_view_model.dart';

/// Step 3: Reviews the upload draft, triggers the upload, and links to the post.
class ReviewUploadScreen extends StatelessWidget {
  const ReviewUploadScreen({
    super.key,
    required this.viewModel,
  });

  final UploadFlowViewModel viewModel;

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

  @override
  Widget build(BuildContext context) {
    final draft = viewModel.draft;
    final result = viewModel.uploadResult;
    final isUploading = viewModel.isUploading;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Expanded(
          child: MediaPreviewLayout(
            draft: draft,
            title: result == null ? 'Ready to Upload' : 'Upload Complete',
            subtitle: result == null
                ? 'Review your post summary and press Upload to submit.'
                : 'Your post has been submitted (dummy preview mode).',
            children: [
              _SummaryCard(draft: draft),
              if (viewModel.errorMessage != null) ...[
                const SizedBox(height: 16),
                Card(
                  color: colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      viewModel.errorMessage!,
                      style: TextStyle(color: colorScheme.onErrorContainer),
                    ),
                  ),
                ),
              ],
              if (isUploading) ...[
                const SizedBox(height: 20),
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Sending post data to remote...'),
                      ],
                    ),
                  ),
                ),
              ],
              if (result != null) ...[
                const SizedBox(height: 20),
                _ResultCard(
                  result: result,
                  onOpenBrowser: () => _openInBrowser(context, result.postUrl),
                  onCopyLink: () => _copyLink(context, result.postUrl),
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
                top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
            child: result == null
                ? Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isUploading ? null : viewModel.previousStep,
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
                          onPressed:
                              isUploading ? null : viewModel.submitUpload,
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: Text(isUploading ? 'Uploading...' : 'Upload'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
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
    final mediaLabel = switch (draft.sourceType) {
      MediaSourceType.localFile => '${draft.fileName ?? 'Local file'}$sizeSuffix',
      MediaSourceType.remoteUrl => draft.mediaUrl.trim(),
      MediaSourceType.none => 'None',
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
            if (draft.parentId.trim().isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(label: 'Parent ID', value: draft.parentId.trim()),
            ],
            if (draft.description.trim().isNotEmpty) ...[
              const Divider(height: 20),
              _DetailRow(
                label: 'Description',
                value: draft.description.trim(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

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
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.onOpenBrowser,
    required this.onCopyLink,
  });

  final UploadResult result;
  final VoidCallback onOpenBrowser;
  final VoidCallback onCopyLink;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  result.isDuplicate ? Icons.info_outline : Icons.check_circle,
                  color: result.isDuplicate
                      ? colorScheme.secondary
                      : colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  result.isDuplicate
                      ? 'Duplicate Post #${result.postId}'
                      : 'Post #${result.postId}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                if (result.isDuplicate)
                  Chip(
                    label: const Text('Already exists'),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide.none,
                    backgroundColor:
                        colorScheme.secondary.withValues(alpha: 0.18),
                  )
                else if (result.isDummy)
                  Chip(
                    label: const Text('Dummy'),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide.none,
                    backgroundColor:
                        colorScheme.secondary.withValues(alpha: 0.18),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onOpenBrowser,
              icon: const Icon(Icons.open_in_browser),
              label: const Text('View Post in Browser'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
