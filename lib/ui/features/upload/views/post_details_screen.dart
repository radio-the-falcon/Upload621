import 'package:flutter/material.dart';

import 'package:upload621/domain/models/post_rating.dart';
import 'package:upload621/ui/core/widgets/media_preview_layout.dart';
import 'package:upload621/ui/core/widgets/space_separated_tag_list_box.dart';

import '../view_models/upload_flow_view_model.dart';

/// Step 2: Collects post-level metadata (rating, source, artists, parent ID, notes).
class PostDetailsScreen extends StatefulWidget {
  const PostDetailsScreen({super.key, required this.viewModel});

  final UploadFlowViewModel viewModel;

  @override
  State<PostDetailsScreen> createState() => _PostDetailsScreenState();
}

class _PostDetailsScreenState extends State<PostDetailsScreen> {
  late final TextEditingController _parentIdController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    final draft = widget.viewModel.draft;
    _parentIdController = TextEditingController(text: draft.parentId);
    _descriptionController = TextEditingController(text: draft.description);
  }

  @override
  void dispose() {
    _parentIdController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.viewModel.draft;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Expanded(
          child: MediaPreviewLayout(
            draft: draft,
            title: 'Post Info',
            subtitle:
                'Add rating, source links, artists, and optional post notes.',
            children: [
              Text(
                'Rating',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SegmentedButton<PostRating>(
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (!states.contains(WidgetState.selected)) return null;
                    return switch (draft.rating) {
                      PostRating.safe => Colors.green.shade700,
                      PostRating.questionable => Colors.amber.shade700,
                      PostRating.explicit => Colors.red.shade700,
                    };
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (!states.contains(WidgetState.selected)) return null;
                    return draft.rating == PostRating.questionable
                        ? Colors.black
                        : Colors.white;
                  }),
                ),
                segments: [
                  for (final rating in PostRating.values)
                    ButtonSegment<PostRating>(
                      value: rating,
                      label: Text(rating.label),
                    ),
                ],
                selected: {draft.rating},
                onSelectionChanged: (selection) {
                  widget.viewModel.setRating(selection.first);
                },
              ),
              const SizedBox(height: 20),
              Text(
                'Source',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'You should include: A link to the artists page where this was obtained, '
                'and a link to the submission page where this image was obtained. '
                'No available source should ONLY be used if the content has never been posted online anywhere else.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 10),
              SpaceSeparatedTagListBox(
                tags: draft.sourceUrls,
                onAddTag: widget.viewModel.addSourceUrl,
                onUpdateTag: widget.viewModel.updateSourceUrl,
                onRemoveTag: widget.viewModel.removeSourceUrl,
                hintText: 'Paste URL and press Space to add (max 10)...',
                entryIcon: Icons.link,
                inputIcon: Icons.public,
                keyboardType: TextInputType.url,
                maxEntries: UploadFlowViewModel.maxSourceUrls,
                enabled: !draft.noAvailableSource,
              ),
              if (!draft.noAvailableSource &&
                  !widget.viewModel.areSourceUrlsValid) ...[
                const SizedBox(height: 6),
                Text(
                  'Each source must be a valid http:// or https:// URL.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.error),
                ),
              ],
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => widget.viewModel.setNoAvailableSource(
                    !draft.noAvailableSource,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale: 0.78,
                          child: Checkbox(
                            value: draft.noAvailableSource,
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: (value) => widget.viewModel
                                .setNoAvailableSource(value ?? false),
                          ),
                        ),
                        Text(
                          'No available source',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontSize: 11.5,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Artist & Contributors',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SpaceSeparatedTagListBox(
                tags: draft.artistTags,
                onAddTag: widget.viewModel.addArtistTag,
                onUpdateTag: widget.viewModel.updateArtistTag,
                onRemoveTag: widget.viewModel.removeArtistTag,
                onSearchTags: (query) => widget.viewModel.searchTags(
                  query,
                  categories: const [1, 2],
                ),
                hintText: 'Type artist tag and press Space to add...',
                entryIcon: Icons.brush_outlined,
                inputIcon: Icons.person_add_alt_1,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _parentIdController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Parent Post ID (optional)',
                  hintText: 'e.g. 1234567',
                  prefixIcon: const Icon(Icons.account_tree_outlined),
                  errorText: widget.viewModel.isParentIdValid
                      ? null
                      : 'Parent ID must be a positive number',
                ),
                onChanged: widget.viewModel.setParentId,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descriptionController,
                maxLines: 4,
                minLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'Artist commentary or extra notes...',
                  alignLabelWithHint: true,
                ),
                onChanged: widget.viewModel.setDescription,
              ),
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
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.viewModel.previousStep,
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
                    onPressed: widget.viewModel.canProceedFromDetails
                        ? widget.viewModel.nextStep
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
          ),
        ),
      ],
    );
  }
}
