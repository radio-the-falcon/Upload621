import 'package:flutter/material.dart';

import 'package:upload621/domain/models/e621_pool.dart';
import 'package:upload621/ui/core/widgets/media_preview_layout.dart';

import '../view_models/upload_flow_view_model.dart';

/// Step 5: Optional pool selection (Create Pool, Use Existing Pool, or Don't Use Pool).
class PoolSetupScreen extends StatefulWidget {
  const PoolSetupScreen({super.key, required this.viewModel});

  final UploadFlowViewModel viewModel;

  @override
  State<PoolSetupScreen> createState() => _PoolSetupScreenState();
}

class _PoolSetupScreenState extends State<PoolSetupScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _searchController;

  bool _isSearching = false;
  String? _searchError;
  List<E621Pool> _searchResults = const [];

  @override
  void initState() {
    super.initState();
    final poolDraft = widget.viewModel.draft.poolDraft;
    _nameController = TextEditingController(text: poolDraft.name);
    _descriptionController = TextEditingController(text: poolDraft.description);
    _searchController = TextEditingController(
      text: poolDraft.existingPoolId?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performPoolSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final numericId = int.tryParse(query);
      if (numericId != null && numericId > 0) {
        final pool = await widget.viewModel.loadPoolById(numericId);
        if (!mounted) return;
        setState(() {
          _searchResults = [pool];
        });
      } else {
        final results = await widget.viewModel.searchPools(query);
        if (!mounted) return;
        setState(() {
          _searchResults = results;
          if (results.isEmpty) {
            _searchError = 'No pools found matching "$query".';
          }
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searchError = error.toString();
        _searchResults = const [];
      });
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.viewModel.draft;
    final poolDraft = draft.poolDraft;
    final colorScheme = Theme.of(context).colorScheme;
    final postCountLabel = draft.isBulk
        ? '${draft.bulkItems.length} posts'
        : 'this post';

    return Column(
      children: [
        Expanded(
          child: MediaPreviewLayout(
            draft: draft,
            title: 'Pool (Optional)',
            subtitle:
                'Group $postCountLabel into a comic series or collection pool, or skip this step.',
            children: [
              Row(
                children: [
                  Expanded(
                    child: _ModeChoiceButton(
                      label: 'Create Pool',
                      icon: Icons.add_box_outlined,
                      selected: poolDraft.mode == PoolActionMode.create,
                      onPressed: () =>
                          widget.viewModel.setPoolMode(PoolActionMode.create),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ModeChoiceButton(
                      label: 'Use Existing Pool',
                      icon: Icons.playlist_add_outlined,
                      selected: poolDraft.mode == PoolActionMode.existing,
                      onPressed: () =>
                          widget.viewModel.setPoolMode(PoolActionMode.existing),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ModeChoiceButton(
                      label: "Don't Use Pool",
                      icon: Icons.block_outlined,
                      selected: poolDraft.mode == PoolActionMode.none,
                      onPressed: () =>
                          widget.viewModel.setPoolMode(PoolActionMode.none),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (poolDraft.mode == PoolActionMode.none)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Posts will be uploaded without being added to any pool.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (poolDraft.mode == PoolActionMode.create)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'New Pool Details',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Pool Name *',
                            hintText: 'e.g. My_Comic_Series',
                            prefixIcon: Icon(Icons.title),
                          ),
                          onChanged: widget.viewModel.setPoolName,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _descriptionController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Description (optional)',
                            hintText: 'Short summary of the pool...',
                            alignLabelWithHint: true,
                          ),
                          onChanged: widget.viewModel.setPoolDescription,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Category',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<PoolCategory>(
                          segments: [
                            for (final category in PoolCategory.values)
                              ButtonSegment<PoolCategory>(
                                value: category,
                                label: Text(category.label),
                              ),
                          ],
                          selected: {poolDraft.category},
                          onSelectionChanged: (selection) {
                            widget.viewModel.setPoolCategory(selection.first);
                          },
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Series: Ordered sequences such as comics or multi-part stories.\n'
                          'Collection: Related, non-sequential sets such as alts or themed packs.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Find Existing Pool',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                decoration: const InputDecoration(
                                  labelText: 'Pool Name or Numeric ID',
                                  hintText: 'e.g. 12345 or comic_name',
                                  prefixIcon: Icon(Icons.search),
                                ),
                                onSubmitted: (_) => _performPoolSearch(),
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton.tonalIcon(
                              onPressed: _isSearching
                                  ? null
                                  : _performPoolSearch,
                              icon: _isSearching
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.search),
                              label: const Text('Lookup'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_searchError != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _searchError!,
                            style: TextStyle(color: colorScheme.error),
                          ),
                        ],
                        if (poolDraft.existingPool != null) ...[
                          const SizedBox(height: 14),
                          _SelectedPoolBanner(
                            pool: poolDraft.existingPool!,
                            addingCount: draft.isBulk
                                ? draft.bulkItems.length
                                : 1,
                            onClear: () =>
                                widget.viewModel.selectExistingPool(null),
                          ),
                        ],
                        if (_searchResults.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 220),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: _searchResults.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final pool = _searchResults[index];
                                final isSelected =
                                    poolDraft.existingPool?.id == pool.id;
                                return ListTile(
                                  selected: isSelected,
                                  leading: Icon(
                                    isSelected
                                        ? Icons.check_circle
                                        : Icons.collections_bookmark_outlined,
                                    color: isSelected
                                        ? colorScheme.primary
                                        : null,
                                  ),
                                  title: Text(
                                    '${pool.displayName} (#${pool.id})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${pool.category.label} · ${pool.effectivePostCount} posts'
                                    '${pool.description.trim().isNotEmpty ? ' · ${pool.description.trim()}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () =>
                                      widget.viewModel.selectExistingPool(pool),
                                );
                              },
                            ),
                          ),
                        ],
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
                    onPressed: widget.viewModel.canProceedFromPool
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

class _ModeChoiceButton extends StatelessWidget {
  const _ModeChoiceButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    if (selected) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, textAlign: TextAlign.center),
        style: style,
      );
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, textAlign: TextAlign.center),
      style: style,
    );
  }
}

class _SelectedPoolBanner extends StatelessWidget {
  const _SelectedPoolBanner({
    required this.pool,
    required this.addingCount,
    required this.onClear,
  });

  final E621Pool pool;
  final int addingCount;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selected: ${pool.displayName} (#${pool.id})',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${pool.category.label} · ${pool.effectivePostCount} existing posts (+$addingCount new)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Clear selection',
            onPressed: onClear,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}
