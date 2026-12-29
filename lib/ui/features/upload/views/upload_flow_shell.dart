import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:upload621/domain/models/e621_user_profile.dart';
import 'package:upload621/ui/core/widgets/app_brand_title.dart';
import 'package:url_launcher/url_launcher.dart';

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

  static const double _appBarControlHeight = 32;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            leadingWidth: 132,
            leading: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Center(
                child: SizedBox(
                  height: _appBarControlHeight,
                  child: OutlinedButton.icon(
                    onPressed:
                        (viewModel.isUploading || viewModel.isApplyingPool)
                        ? null
                        : () => _handleHomeTap(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, _appBarControlHeight),
                      maximumSize: const Size(
                        double.infinity,
                        _appBarControlHeight,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('New post'),
                  ),
                ),
              ),
            ),
            title: const AppBrandTitle(),
            actions: [
              if (viewModel.currentStep != UploadStep.selectMedia &&
                  viewModel.uploadResult == null &&
                  !viewModel.isUploading &&
                  !viewModel.isApplyingPool)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SizedBox(
                      height: _appBarControlHeight,
                      child: TextButton.icon(
                        onPressed: () async {
                          await viewModel.saveCurrentAsDraft();
                          viewModel.resetFlow();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Draft saved to ~/.upload621/drafts.',
                              ),
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, _appBarControlHeight),
                          maximumSize: const Size(
                            double.infinity,
                            _appBarControlHeight,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Save as draft'),
                      ),
                    ),
                  ),
                ),
              if (authViewModel != null)
                ListenableBuilder(
                  listenable: authViewModel!,
                  builder: (context, _) {
                    final credentials = authViewModel!.credentials;
                    if (credentials == null) {
                      return const SizedBox.shrink();
                    }
                    final profile = authViewModel!.userProfile;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (profile != null)
                          _UploadQuotaBadge(profile: profile),
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Tooltip(
                            message: profile != null
                                ? 'Upload karma: ${profile.uploadKarma} • Open e621.net/users/${profile.id}'
                                : credentials.username,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: profile != null
                                    ? () => launchUrl(
                                        Uri.parse(
                                          'https://e621.net/users/${profile.id}',
                                        ),
                                        mode: LaunchMode.externalApplication,
                                      )
                                    : null,
                                child: SizedBox(
                                  height: _appBarControlHeight,
                                  child: Ink(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Center(
                                      widthFactor: 1,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            credentials.username,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onPrimary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          if (profile != null) ...[
                                            const SizedBox(width: 6),
                                            Text(
                                              '🌟',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    shadows: const [
                                                      Shadow(
                                                        offset: Offset(-1, -1),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                      Shadow(
                                                        offset: Offset(1, -1),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                      Shadow(
                                                        offset: Offset(1, 1),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                      Shadow(
                                                        offset: Offset(-1, 1),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                      Shadow(
                                                        offset: Offset(0, -1.2),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                      Shadow(
                                                        offset: Offset(0, 1.2),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                      Shadow(
                                                        offset: Offset(-1.2, 0),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                      Shadow(
                                                        offset: Offset(1.2, 0),
                                                        color: Colors.black,
                                                        blurRadius: 0.5,
                                                      ),
                                                    ],
                                                  ),
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${profile.uploadKarma}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onPrimary,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _AltOnlyErrorLogsButton(
                          onPressed: () => _showErrorLogsDialog(context),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: IconButton(
                            tooltip: 'Sign out / change API key',
                            onPressed: authViewModel!.logout,
                            style: IconButton.styleFrom(
                              fixedSize: const Size(
                                _appBarControlHeight,
                                _appBarControlHeight,
                              ),
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.logout, size: 20),
                          ),
                        ),
                      ],
                    );
                  },
                ),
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
                        authViewModel: authViewModel,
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

class _AltOnlyErrorLogsButton extends StatefulWidget {
  const _AltOnlyErrorLogsButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_AltOnlyErrorLogsButton> createState() =>
      _AltOnlyErrorLogsButtonState();
}

class _AltOnlyErrorLogsButtonState extends State<_AltOnlyErrorLogsButton> {
  late bool _isAltPressed = HardwareKeyboard.instance.isAltPressed;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    final pressed = HardwareKeyboard.instance.isAltPressed;
    if (pressed != _isAltPressed && mounted) {
      setState(() => _isAltPressed = pressed);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAltPressed) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: 'View error logs',
      onPressed: widget.onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size(32, 32),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: const Icon(Icons.receipt_long_outlined, size: 20),
    );
  }
}

class _UploadQuotaBadge extends StatelessWidget {
  const _UploadQuotaBadge({required this.profile});

  final E621UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final uploadLimitUrl = 'https://e621.net/users/${profile.id}/upload_limit';
    if (profile.canUploadFree) {
      final freeTextColor = Colors.white.withValues(alpha: 0.88);
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Tooltip(
          message:
              'Uploads bypass the review queue • Total uploads: ${profile.postUploadCount}\n'
              'Click to open e621.net/users/${profile.id}/upload_limit',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => launchUrl(
                Uri.parse(uploadLimitUrl),
                mode: LaunchMode.externalApplication,
              ),
              child: SizedBox(
                height: 32,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      'Unlimited uploads',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: freeTextColor,
                        decoration: TextDecoration.underline,
                        decorationColor: freeTextColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final remaining = profile.remainingUploadSlots;
    final isAtLimit = profile.isUploadLimitReached;

    final slotNoun = remaining == 1 ? 'slot' : 'slots';
    final labelText = '$remaining $slotNoun left';

    final tooltipMessage = isAtLimit
        ? 'You have reached your unapproved upload limit. You can save drafts '
              'to upload later until a moderator clears your queue.\n'
              'Click to open e621.net/users/${profile.id}/upload_limit'
        : 'Open e621.net/users/${profile.id}/upload_limit';

    final textColor = isAtLimit
        ? const Color(0xFFFCA5A5)
        : Colors.white.withValues(alpha: 0.88);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Tooltip(
        message: tooltipMessage,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => launchUrl(
              Uri.parse(uploadLimitUrl),
              mode: LaunchMode.externalApplication,
            ),
            child: SizedBox(
              height: 32,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  widthFactor: 1,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isAtLimit) ...[
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 14,
                          color: textColor,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        labelText,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: textColor,
                          fontWeight: isAtLimit ? FontWeight.w600 : null,
                          decoration: TextDecoration.underline,
                          decorationColor: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
