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
            onBulkItemRatingChanged: widget.viewModel.setBulkItemRating,
            children: [
              Text(
                'Rating',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              _RatingSelector(
                activeRatings: draft.isBulk
                    ? {
                        for (final item in draft.bulkItems)
                          item.effectiveRating(draft.rating),
                      }
                    : {draft.rating},
                onSelect: widget.viewModel.setRating,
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
                enabled: !(draft.isBulk && draft.useFirstAsParent),
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Parent Post ID (optional)',
                  hintText: (draft.isBulk && draft.useFirstAsParent)
                      ? 'First image in batch will be used as parent'
                      : 'e.g. 1234567',
                  prefixIcon: const Icon(Icons.account_tree_outlined),
                  errorText: widget.viewModel.isParentIdValid
                      ? null
                      : 'Parent ID must be a positive number',
                ),
                onChanged: widget.viewModel.setParentId,
              ),
              if (draft.isBulk)
                Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => widget.viewModel.setUseFirstAsParent(
                      !draft.useFirstAsParent,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: 0.85,
                            child: Checkbox(
                              value: draft.useFirstAsParent,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: (value) => widget.viewModel
                                  .setUseFirstAsParent(value ?? false),
                            ),
                          ),
                          Text(
                            'Use first image in batch as parent',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 11.5,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.72,
                                  ),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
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

class _RatingSelector extends StatelessWidget {
  const _RatingSelector({required this.activeRatings, required this.onSelect});

  final Set<PostRating> activeRatings;
  final void Function(PostRating rating) onSelect;

  Color _ratingColor(PostRating rating) => switch (rating) {
    PostRating.safe => Colors.green.shade700,
    PostRating.questionable => Colors.amber.shade700,
    PostRating.explicit => Colors.red.shade700,
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isMixed = activeRatings.length > 1;
    final borderColor = colorScheme.outline.withValues(alpha: 0.7);

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            for (var i = 0; i < PostRating.values.length; i++) ...[
              if (i > 0) Container(width: 1, color: borderColor),
              Expanded(
                child: _RatingSegment(
                  rating: PostRating.values[i],
                  isSelected: activeRatings.contains(PostRating.values[i]),
                  isMixed: isMixed,
                  color: _ratingColor(PostRating.values[i]),
                  onTap: () => onSelect(PostRating.values[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RatingSegment extends StatelessWidget {
  const _RatingSegment({
    required this.rating,
    required this.isSelected,
    required this.isMixed,
    required this.color,
    required this.onTap,
  });

  final PostRating rating;
  final bool isSelected;
  final bool isMixed;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fgColor = isSelected
        ? (rating == PostRating.questionable && !isMixed
              ? Colors.black
              : Colors.white)
        : colorScheme.onSurface;

    return Material(
      color: isSelected && !isMixed ? color : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: CustomPaint(
          painter: isSelected && isMixed
              ? _DiagonalStripesPainter(color: color)
              : null,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected && !isMixed) ...[
                      Icon(Icons.check, size: 16, color: fgColor),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      rating.label,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: fgColor,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        shadows: isSelected && isMixed
                            ? const [
                                Shadow(color: Colors.black54, blurRadius: 4),
                              ]
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagonalStripesPainter extends CustomPainter {
  const _DiagonalStripesPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final basePaint = Paint()..color = color.withValues(alpha: 0.28);
    canvas.drawRect(Offset.zero & size, basePaint);

    final stripePaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke;

    const step = 10.0;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiagonalStripesPainter oldDelegate) =>
      oldDelegate.color != color;
}
