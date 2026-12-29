import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:upload621/domain/models/allowed_media_formats.dart';
import 'package:upload621/domain/models/bulk_media_item.dart';
import 'package:upload621/domain/models/saved_upload_draft.dart';
import 'package:upload621/domain/models/upload_draft.dart';
import 'package:upload621/domain/models/upload_whitelist.dart';
import 'package:upload621/ui/core/widgets/app_credit_footer.dart';
import 'package:upload621/ui/core/widgets/media_thumbnail_card.dart';
import 'package:upload621/ui/core/widgets/space_separated_tag_list_box.dart';
import 'package:upload621/ui/core/widgets/video_first_frame_preview.dart';

import '../view_models/upload_flow_view_model.dart';

/// Step 1: Allows the user to select a local image or paste a remote URL.
class SelectMediaScreen extends StatefulWidget {
  const SelectMediaScreen({super.key, required this.viewModel});

  final UploadFlowViewModel viewModel;

  @override
  State<SelectMediaScreen> createState() => _SelectMediaScreenState();
}

class _SelectMediaScreenState extends State<SelectMediaScreen> {
  String _pendingUrlText = '';
  int _urlInputResetToken = 0;
  bool _isDragging = false;

  void _resetPendingUrlInput() {
    _pendingUrlText = '';
    _urlInputResetToken++;
  }

  Future<void> _pickImages({bool append = false}) async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Select Media to Upload',
        type: FileType.custom,
        allowedExtensions: AllowedMediaFormats.allowedExtensions,
      );

      if (files.isEmpty) return;

      final validItems = <BulkMediaItem>[];
      final errors = <String>[];
      for (final file in files) {
        final sizeBytes = await file.length();
        final validationError = AllowedMediaFormats.validateLocalFile(
          fileName: file.name,
          sizeBytes: sizeBytes,
        );
        if (validationError != null) {
          errors.add('${file.name}: $validationError');
          continue;
        }
        final format = AllowedMediaFormats.matchFilenameOrUrl(file.name);
        final isVideo = format?.isVideo == true;
        final bytes = !isVideo ? await file.readAsBytes() : null;
        final filePath = file.path;
        validItems.add(
          BulkMediaItem(
            id: (filePath != null && filePath.isNotEmpty)
                ? filePath
                : '${file.name}_${DateTime.now().microsecondsSinceEpoch}',
            fileName: file.name,
            filePath: filePath,
            fileBytes: bytes,
            fileSizeBytes: sizeBytes,
          ),
        );
      }

      if (!mounted) return;
      if (errors.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errors.first)));
      }
      if (validItems.isEmpty) return;

      _resetPendingUrlInput();
      if (append) {
        widget.viewModel.addBulkFiles(validItems);
      } else {
        widget.viewModel.setBulkFiles(validItems);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to pick file: $error')));
    }
  }

  Future<void> _handleDroppedFiles(DropDoneDetails details) async {
    if (details.files.isEmpty) return;
    try {
      final validItems = <BulkMediaItem>[];
      final errors = <String>[];
      for (final dropped in details.files) {
        final sizeBytes = await dropped.length();
        final validationError = AllowedMediaFormats.validateLocalFile(
          fileName: dropped.name,
          sizeBytes: sizeBytes,
        );
        if (validationError != null) {
          errors.add('${dropped.name}: $validationError');
          continue;
        }
        final format = AllowedMediaFormats.matchFilenameOrUrl(dropped.name);
        final isVideo = format?.isVideo == true;
        final bytes = !isVideo ? await dropped.readAsBytes() : null;
        validItems.add(
          BulkMediaItem(
            id: dropped.path.isNotEmpty
                ? dropped.path
                : '${dropped.name}_${DateTime.now().microsecondsSinceEpoch}',
            fileName: dropped.name,
            filePath: dropped.path,
            fileBytes: bytes,
            fileSizeBytes: sizeBytes,
          ),
        );
      }

      if (!mounted) return;
      if (errors.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errors.first)));
      }
      if (validItems.isEmpty) return;

      _resetPendingUrlInput();
      if (widget.viewModel.draft.isBulk ||
          widget.viewModel.draft.sourceType == MediaSourceType.localFile) {
        widget.viewModel.addBulkFiles(validItems);
      } else {
        widget.viewModel.setBulkFiles(validItems);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load dropped file: $error')),
      );
    }
  }

  List<String> _parseUrlEntries(String raw) {
    return raw
        .split(RegExp(r'[\s\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }

  void _onUrlInputChanged(String text) {
    final draft = widget.viewModel.draft;
    final hadCommittedSingleUrl =
        _pendingUrlText.isEmpty &&
        !draft.isBulk &&
        draft.sourceType == MediaSourceType.remoteUrl &&
        draft.mediaUrl.trim().isNotEmpty;
    _pendingUrlText = text;
    final entries = _parseUrlEntries(text);

    if (text.isEmpty && (hadCommittedSingleUrl || draft.isBulk)) {
      setState(() {});
      return;
    }

    if (!hadCommittedSingleUrl &&
        !draft.isBulk &&
        draft.sourceType != MediaSourceType.localFile &&
        entries.length <= 1) {
      widget.viewModel.setMediaUrl(text);
    } else {
      setState(() {});
    }
  }

  Future<void> _showResumeDraftDialog() async {
    var drafts = await widget.viewModel.loadSavedDrafts();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final retryDrafts = [
              for (final d in drafts)
                if (d.isRetryLater) d,
            ];
            final regularDrafts = [
              for (final d in drafts)
                if (!d.isRetryLater) d,
            ];

            Widget buildDraftTile(SavedUploadDraft item) {
              final localTime = item.savedAt.toLocal();
              final dateLabel =
                  '${localTime.year}-${localTime.month.toString().padLeft(2, '0')}-${localTime.day.toString().padLeft(2, '0')} '
                  '${localTime.hour.toString().padLeft(2, '0')}:${localTime.minute.toString().padLeft(2, '0')}';
              final tagCount = item.draft.countedTagCount;
              final sourceCount = item.draft.sourceUrls.length;
              final subtitle =
                  '${item.draft.rating.label} · $tagCount tags · '
                  '${item.draft.noAvailableSource ? 'No source' : '$sourceCount sources'} · '
                  'Saved $dateLabel';

              return ListTile(
                leading: Icon(
                  item.isRetryLater
                      ? Icons.replay_circle_filled_outlined
                      : item.draft.sourceType == MediaSourceType.localFile
                      ? Icons.insert_drive_file_outlined
                      : item.draft.sourceType == MediaSourceType.remoteUrl
                      ? Icons.link
                      : Icons.edit_note,
                  color: item.isRetryLater
                      ? Theme.of(context).colorScheme.secondary
                      : null,
                ),
                title: Text(
                  item.displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: 'Delete draft',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    await widget.viewModel.deleteSavedDraft(item.id);
                    drafts = await widget.viewModel.loadSavedDrafts();
                    setDialogState(() {});
                  },
                ),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(this.context);
                  Navigator.of(dialogContext).pop();
                  await widget.viewModel.resumeDraft(item);
                  final missing = widget.viewModel.missingDraftFiles;
                  if (missing.isNotEmpty) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Missing local file(s): ${missing.join(', ')}',
                        ),
                      ),
                    );
                  }
                },
              );
            }

            return AlertDialog(
              title: const Text('Saved Drafts'),
              content: SizedBox(
                width: 520,
                height: 360,
                child: drafts.isEmpty
                    ? Center(
                        child: Text(
                          'No saved drafts yet.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.onSurface
                                    .withValues(alpha: 0.7),
                              ),
                        ),
                      )
                    : ListView(
                        children: [
                          if (retryDrafts.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                              child: Text(
                                'Retry Later Uploads (${retryDrafts.length})',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .secondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            for (var i = 0; i < retryDrafts.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              buildDraftTile(retryDrafts[i]),
                            ],
                            if (regularDrafts.isNotEmpty)
                              const SizedBox(height: 12),
                          ],
                          if (regularDrafts.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                              child: Text(
                                'Saved Drafts (${regularDrafts.length})',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            for (var i = 0; i < regularDrafts.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              buildDraftTile(regularDrafts[i]),
                            ],
                          ],
                        ],
                      ),
              ),
              actions: [
                TextButton(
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

  @override
  Widget build(BuildContext context) {
    final draft = widget.viewModel.draft;
    final colorScheme = Theme.of(context).colorScheme;
    final committedRemoteUrls = draft.isBulk
        ? widget.viewModel.remoteUrls
        : (draft.sourceType == MediaSourceType.remoteUrl &&
                  draft.mediaUrl.trim().isNotEmpty &&
                  _pendingUrlText.trim() != draft.mediaUrl.trim()
              ? [draft.mediaUrl.trim()]
              : const <String>[]);
    final pendingEntries = _parseUrlEntries(_pendingUrlText);
    final allCheckedUrls = [
      ...committedRemoteUrls,
      for (final entry in pendingEntries)
        if (!committedRemoteUrls.contains(entry)) entry,
    ];

    final invalidErrors = <String>[];
    final suggestedCommitted = <(int index, String suggested)>[];
    final suggestedPending = <String>[];

    for (var i = 0; i < committedRemoteUrls.length; i++) {
      final url = committedRemoteUrls[i];
      final err = UploadWhitelist.validateUrl(url);
      if (err != null) {
        invalidErrors.add(err);
        final suggestion = UploadWhitelist.suggestWhitelistedUrl(url);
        if (suggestion != null) {
          suggestedCommitted.add((i, suggestion));
        }
      }
    }

    for (final entry in pendingEntries) {
      if (committedRemoteUrls.contains(entry)) continue;
      final err = UploadWhitelist.validateUrl(entry);
      if (err != null) {
        invalidErrors.add(err);
        final suggestion = UploadWhitelist.suggestWhitelistedUrl(entry);
        if (suggestion != null) {
          suggestedPending.add(suggestion);
        }
      }
    }

    final urlError = invalidErrors.isEmpty
        ? null
        : invalidErrors.length == 1
        ? invalidErrors.first
        : '${invalidErrors.length} URLs are not whitelisted.';
    final matchedRule = allCheckedUrls.length == 1 && invalidErrors.isEmpty
        ? UploadWhitelist.matchUrl(allCheckedUrls.first)
        : null;
    final allSuggestions = [
      for (final pair in suggestedCommitted) pair.$2,
      ...suggestedPending,
    ];

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Select Media',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose a file from your device or paste a direct media URL.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 20),
                DropTarget(
                  onDragEntered: (_) => setState(() => _isDragging = true),
                  onDragExited: (_) => setState(() => _isDragging = false),
                  onDragDone: (details) {
                    setState(() => _isDragging = false);
                    _handleDroppedFiles(details);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: _isDragging
                          ? Border.all(color: colorScheme.primary, width: 2)
                          : null,
                    ),
                    child: draft.isBulk
                        ? _BulkMediaQueueCard(
                            items: draft.bulkItems,
                            onReorder: widget.viewModel.reorderBulkItems,
                            onMove: widget.viewModel.moveBulkItem,
                            onRemove: widget.viewModel.removeBulkItem,
                            onSortByFilename:
                                widget.viewModel.sortBulkItemsByFilename,
                            onAddMore: () => _pickImages(append: true),
                            onClearAll: () {
                              setState(_resetPendingUrlInput);
                              widget.viewModel.clearMedia();
                            },
                          )
                        : _MediaPreviewCard(
                            draft: draft,
                            onPickImage: () => _pickImages(append: false),
                            onClear: () {
                              setState(_resetPendingUrlInput);
                              widget.viewModel.clearMedia();
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => _pickImages(append: draft.isBulk),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(
                          draft.isBulk
                              ? 'Add More Files'
                              : draft.sourceType == MediaSourceType.localFile
                              ? 'Change / Add Files'
                              : 'Select File(s) from Device',
                        ),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _showResumeDraftDialog,
                        icon: const Icon(Icons.history),
                        label: const Text('Resume draft post'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'OR PASTE URL',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.1,
                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Direct Media URLs',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                SpaceSeparatedTagListBox(
                  key: ValueKey(_urlInputResetToken),
                  tags: committedRemoteUrls,
                  onAddTag: widget.viewModel.addRemoteUrl,
                  onUpdateTag: widget.viewModel.updateRemoteUrlAt,
                  onRemoveTag: widget.viewModel.removeRemoteUrlAt,
                  onTextChanged: _onUrlInputChanged,
                  hintText:
                      'Paste media URL and press Space or Enter to add...',
                  entryIcon: Icons.link,
                  inputIcon: Icons.add_link,
                  keyboardType: TextInputType.url,
                ),
                if (matchedRule != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Whitelisted: ${matchedRule.name}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colorScheme.primary),
                  ),
                ],
                if (urlError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    urlError,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colorScheme.error),
                  ),
                ],
                if (allSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            allSuggestions.length == 1
                                ? 'Whitelisted original URL available:'
                                : '${allSuggestions.length} whitelisted original URLs available:',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            allSuggestions.join('\n'),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonalIcon(
                              onPressed: () {
                                for (final pair in suggestedCommitted) {
                                  widget.viewModel.updateRemoteUrlAt(
                                    pair.$1,
                                    pair.$2,
                                  );
                                }
                                if (suggestedPending.isNotEmpty) {
                                  if (committedRemoteUrls.isEmpty &&
                                      suggestedPending.length == 1 &&
                                      !draft.isBulk &&
                                      draft.sourceType !=
                                          MediaSourceType.localFile) {
                                    widget.viewModel.setMediaUrl(
                                      suggestedPending.first,
                                    );
                                  } else {
                                    widget.viewModel.addRemoteUrls(
                                      suggestedPending,
                                    );
                                  }
                                  setState(_resetPendingUrlInput);
                                }
                              },
                              icon: const Icon(Icons.auto_fix_high, size: 16),
                              label: Text(
                                allSuggestions.length == 1
                                    ? 'Use suggested URL'
                                    : 'Use suggested URLs',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _AllowedFormatsCard(),
                const SizedBox(height: 10),
                const _WhitelistedDomainsCard(),
                const SizedBox(height: 16),
                const AppCreditFooter(),
              ],
            ),
          ),
        ),
        _BottomActionBar(
          primaryLabel: 'Next',
          onPrimaryPressed: widget.viewModel.canProceedFromMedia
              ? widget.viewModel.nextStep
              : null,
        ),
      ],
    );
  }
}

class _MediaPreviewCard extends StatelessWidget {
  const _MediaPreviewCard({
    required this.draft,
    required this.onPickImage,
    required this.onClear,
  });

  final UploadDraft draft;
  final VoidCallback onPickImage;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: draft.hasMedia ? null : onPickImage,
        child: SizedBox(
          height: 220,
          child: switch (draft.sourceType) {
            MediaSourceType.localFile => _buildLocalPreview(
              context,
              colorScheme,
            ),
            MediaSourceType.remoteUrl => _buildRemotePreview(
              context,
              colorScheme,
            ),
            MediaSourceType.none => _buildEmptyState(context, colorScheme),
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 48,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'No image selected yet',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Drag and drop a file here, click to select, or paste a URL below',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalPreview(BuildContext context, ColorScheme colorScheme) {
    final fileName = draft.fileName ?? 'Selected file';
    final format = AllowedMediaFormats.matchFilenameOrUrl(fileName);
    final previewBytes = draft.fileBytes ?? draft.thumbnailBytes;
    final sizeText = draft.fileSizeBytes != null
        ? ' (${AllowedMediaFormats.formatBytes(draft.fileSizeBytes!)})'
        : '';

    return Stack(
      fit: StackFit.expand,
      children: [
        if (previewBytes != null)
          Image.memory(previewBytes, fit: BoxFit.contain)
        else if (format?.isVideo == true &&
            draft.filePath != null &&
            draft.filePath!.isNotEmpty)
          VideoFirstFramePreview(
            filePath: draft.filePath,
            fit: BoxFit.contain,
            allowPlaybackControls: true,
            fallback: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.movie_outlined,
                    size: 48,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${format!.name} file ready',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          )
        else
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  format?.isVideo == true
                      ? Icons.movie_outlined
                      : Icons.insert_drive_file_outlined,
                  size: 48,
                  color: colorScheme.primary,
                ),
                if (format != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${format.name} file ready',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ],
            ),
          ),
        Positioned(
          top: 8,
          right: 8,
          child: IconButton.filledTonal(
            tooltip: 'Remove file',
            onPressed: onClear,
            icon: const Icon(Icons.close),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: Colors.black.withValues(alpha: 0.6),
            child: Text(
              '$fileName$sizeText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRemotePreview(BuildContext context, ColorScheme colorScheme) {
    final url = draft.mediaUrl.trim();
    final isVideo =
        AllowedMediaFormats.matchFilenameOrUrl(url)?.isVideo == true;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (isVideo)
          VideoFirstFramePreview(
            mediaUrl: url,
            fit: BoxFit.contain,
            allowPlaybackControls: true,
            fallback: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.movie_outlined,
                      size: 40,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Video URL ready (preview unavailable)',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Image.network(
            url,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return const Center(child: CircularProgressIndicator());
            },
            errorBuilder: (context, error, stackTrace) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        size: 40,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'URL ready (preview unavailable)',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        draft.mediaUrl.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        Positioned(
          top: 8,
          right: 8,
          child: IconButton.filledTonal(
            tooltip: 'Remove URL',
            onPressed: onClear,
            icon: const Icon(Icons.close),
          ),
        ),
      ],
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.primaryLabel,
    required this.onPrimaryPressed,
  });

  final String primaryLabel;
  final VoidCallback? onPrimaryPressed;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
        ),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onPrimaryPressed,
            icon: const Icon(Icons.arrow_forward),
            label: Text(primaryLabel),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
          ),
        ),
      ),
    );
  }
}

class _AllowedFormatsCard extends StatelessWidget {
  const _AllowedFormatsCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(Icons.info_outline, color: colorScheme.secondary),
        title: const Text('Allowed Formats & Limits'),
        subtitle: Text(
          'PNG, JPEG, WebP, WebM, MP4 (100 MiB) · GIF, APNG (.png) (20 MiB)',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colorScheme.onSurface.withValues(alpha: 0.7)),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final format in AllowedMediaFormats.all) ...[
            const Divider(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    format.name,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Max ${format.maxSizeMiB} MiB · '
                        '${format.extensions.map((e) => '.$e').join(', ')}',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (format.notes != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          format.notes!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _WhitelistedDomainsCard extends StatelessWidget {
  const _WhitelistedDomainsCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(Icons.verified_user_outlined, color: colorScheme.primary),
        title: const Text('Whitelisted URL Sources'),
        subtitle: Text(
          '${UploadWhitelist.rules.length} allowed domain/path rules for direct URL uploads',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colorScheme.onSurface.withValues(alpha: 0.7)),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final rule in UploadWhitelist.rules) ...[
            const Divider(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 148,
                  child: Text(
                    rule.name,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    rule.urlStub,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BulkMediaQueueCard extends StatelessWidget {
  const _BulkMediaQueueCard({
    required this.items,
    required this.onReorder,
    required this.onMove,
    required this.onRemove,
    required this.onSortByFilename,
    required this.onAddMore,
    required this.onClearAll,
  });

  final List<BulkMediaItem> items;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(int fromIndex, int toIndex) onMove;
  final void Function(int index) onRemove;
  final VoidCallback onSortByFilename;
  final VoidCallback onAddMore;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.collections_outlined, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bulk Upload Queue (${items.length} items)',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Drag or use arrows to set the upload order.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: onSortByFilename,
                  icon: const Icon(Icons.sort_by_alpha, size: 18),
                  label: const Text('Sort by name'),
                ),
                IconButton(
                  tooltip: 'Add more files',
                  onPressed: onAddMore,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                ),
                IconButton(
                  tooltip: 'Clear all',
                  onPressed: onClearAll,
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              ],
            ),
            const Divider(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: items.length,
                onReorder: onReorder,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final sizeLabel = item.fileSizeBytes != null
                      ? AllowedMediaFormats.formatBytes(item.fileSizeBytes!)
                      : '';
                  return Container(
                    key: ValueKey(item.id),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.35,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        ReorderableDragStartListener(
                          index: index,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Icon(
                              Icons.drag_handle,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ),
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: colorScheme.primary,
                          foregroundColor: colorScheme.onPrimary,
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        MediaThumbnailCard(
                          draft: item.isRemote
                              ? UploadDraft(
                                  sourceType: MediaSourceType.remoteUrl,
                                  mediaUrl: item.mediaUrl!,
                                )
                              : UploadDraft(
                                  sourceType: MediaSourceType.localFile,
                                  fileName: item.fileName,
                                  filePath: item.filePath,
                                  fileBytes: item.fileBytes,
                                  thumbnailBytes: item.thumbnailBytes,
                                  fileSizeBytes: item.fileSizeBytes,
                                ),
                          width: 52,
                          height: 52,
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
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              if (item.isRemote)
                                Text(
                                  item.mediaUrl!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: colorScheme.onSurface.withValues(
                                          alpha: 0.65,
                                        ),
                                      ),
                                )
                              else if (sizeLabel.isNotEmpty)
                                Text(
                                  sizeLabel,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: colorScheme.onSurface.withValues(
                                          alpha: 0.65,
                                        ),
                                      ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Move up',
                          onPressed: index > 0
                              ? () => onMove(index, index - 1)
                              : null,
                          icon: const Icon(Icons.arrow_upward, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Move down',
                          onPressed: index < items.length - 1
                              ? () => onMove(index, index + 1)
                              : null,
                          icon: const Icon(Icons.arrow_downward, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Remove',
                          onPressed: () => onRemove(index),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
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
