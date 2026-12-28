import 'package:flutter/material.dart';
import 'package:upload621/ui/core/widgets/app_brand_title.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/step_progress_header.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../view_models/upload_flow_view_model.dart';
import 'characters_species_screen.dart';
import 'pool_setup_screen.dart';
import 'post_details_screen.dart';
import 'post_tags_screen.dart';
import 'review_upload_screen.dart';
import 'select_media_screen.dart';

/// Coordinates the 3-screen upload wizard UI.
class UploadFlowShell extends StatelessWidget {
  const UploadFlowShell({
    super.key,
    required this.viewModel,
    this.authViewModel,
  });

  final UploadFlowViewModel viewModel;
  final AuthViewModel? authViewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: (viewModel.isUploading || viewModel.isApplyingPool)
                  ? null
                  : () => _handleHomeTap(context),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: AppBrandTitle(),
              ),
            ),
            actions: [
              if (viewModel.currentStep != UploadStep.selectMedia &&
                  viewModel.uploadResult == null &&
                  !viewModel.isUploading &&
                  !viewModel.isApplyingPool)
                TextButton.icon(
                  onPressed: () async {
                    await viewModel.saveCurrentAsDraft();
                    viewModel.resetFlow();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Draft saved to ~/.upload621/drafts.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save as draft'),
                ),
              if (authViewModel?.credentials != null) ...[
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      authViewModel!.credentials!.username,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'View error logs',
                  onPressed: () => _showErrorLogsDialog(context),
                  icon: const Icon(Icons.receipt_long_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'Sign out / change API key',
                  onPressed: authViewModel!.logout,
                  icon: const Icon(Icons.logout, size: 20),
                ),
              ],
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: viewModel.currentStep == UploadStep.selectMedia
                    ? 720
                    : 960,
              ),
              child: Column(
                children: [
                  StepProgressHeader(
                    currentStep: viewModel.currentStep.index,
                    labels: const [
                      'Media',
                      'Post Info',
                      'Characters',
                      'Tags',
                      'Pool',
                      'Upload',
                    ],
                  ),
                  Expanded(
                    child: switch (viewModel.currentStep) {
                      UploadStep.selectMedia => SelectMediaScreen(
                        viewModel: viewModel,
                      ),
                      UploadStep.postDetails => PostDetailsScreen(
                        viewModel: viewModel,
                      ),
                      UploadStep.charactersAndSpecies =>
                        CharactersSpeciesScreen(viewModel: viewModel),
                      UploadStep.postTags => PostTagsScreen(
                        viewModel: viewModel,
                      ),
                      UploadStep.poolSetup => PoolSetupScreen(
                        viewModel: viewModel,
                      ),
                      UploadStep.reviewAndUpload => ReviewUploadScreen(
                        viewModel: viewModel,
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleHomeTap(BuildContext context) async {
    final isBulkComplete =
        viewModel.draft.isBulk &&
        viewModel.draft.bulkItems.every((i) => i.isCompleted);
    final isUploadDone = viewModel.uploadResult != null || isBulkComplete;

    if (isUploadDone) {
      viewModel.resetFlow();
      return;
    }

    final hasUnsavedChanges =
        viewModel.currentStep != UploadStep.selectMedia ||
        viewModel.draft.hasMedia;
    if (!hasUnsavedChanges) {
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Return to Home?'),
          content: const Text(
            'Do you want to save a draft or discard your changes?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('cancel'),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('discard'),
              child: const Text('Discard changes'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('save'),
              child: const Text('Save draft'),
            ),
          ],
        );
      },
    );

    if (!context.mounted) return;
    if (action == 'discard') {
      viewModel.resetFlow();
    } else if (action == 'save') {
      await viewModel.saveCurrentAsDraft();
      viewModel.resetFlow();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft saved to ~/.upload621/drafts.')),
      );
    }
  }

  Future<void> _showErrorLogsDialog(BuildContext context) async {
    final auth = authViewModel;
    if (auth == null) return;

    var logs = await auth.loadErrorLogs();
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final formatted = logs.isEmpty
                ? 'No error logs recorded in ~/.upload621.'
                : logs.reversed
                      .map(
                        (e) =>
                            '[${e.timestamp}]'
                            '${e.statusCode != null ? ' (HTTP ${e.statusCode})' : ''}'
                            ' ${e.message}'
                            '${e.responseBody != null ? '\n${e.responseBody}' : ''}',
                      )
                      .join('\n\n---\n\n');

            return AlertDialog(
              title: const Text('Error Logs (~/.upload621)'),
              content: SizedBox(
                width: 560,
                height: 360,
                child: SingleChildScrollView(
                  child: SelectableText(
                    formatted,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontFamily: 'monospace'),
                  ),
                ),
              ),
              actions: [
                if (logs.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      await auth.clearErrorLogs();
                      logs = const [];
                      setDialogState(() {});
                    },
                    child: const Text('Clear'),
                  ),
                if (logs.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: formatted));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Error logs copied.')),
                      );
                    },
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copy'),
                  ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
