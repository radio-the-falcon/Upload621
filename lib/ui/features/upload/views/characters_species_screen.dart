import 'package:flutter/material.dart';

import 'package:upload621/domain/models/character_options.dart';
import 'package:upload621/ui/core/widgets/media_preview_layout.dart';
import 'package:upload621/ui/core/widgets/space_separated_tag_list_box.dart';

import '../view_models/upload_flow_view_model.dart';

/// Step 3: Collects character traits, counts, names, body types, and species.
class CharactersSpeciesScreen extends StatelessWidget {
  const CharactersSpeciesScreen({super.key, required this.viewModel});

  final UploadFlowViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final draft = viewModel.draft;
    final colorScheme = Theme.of(context).colorScheme;
    final combinations = generateSexCombinations(draft.selectedSexes);

    return Column(
      children: [
        Expanded(
          child: MediaPreviewLayout(
            draft: draft,
            title: 'Characters & Species',
            subtitle: 'Select visible character traits and enter character names and species.',
            children: [
              Text(
                'Characters',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Select (and write in) all that apply. Character sex is based only on what is visible in the image. '
                'Outside information or other images should not be used when deciding what tags are used.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final sex in CharacterSex.values)
                    FilterChip(
                      label: Text(sex.label),
                      selected: draft.selectedSexes.contains(sex),
                      onSelected: (_) => viewModel.toggleCharacterSex(sex),
                    ),
                ],
              ),
              if (combinations.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Combinations',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final combo in combinations)
                              FilterChip(
                                label: Text(combo.label),
                                selected: draft.selectedSexCombinations
                                    .contains(combo.tag),
                                onSelected: (_) =>
                                    viewModel.toggleSexCombination(combo.tag),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const Divider(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final count in CharacterCount.values)
                    FilterChip(
                      label: Text(count.label),
                      selected: draft.selectedCharacterCounts.contains(count),
                      onSelected: (_) => viewModel.toggleCharacterCount(count),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SpaceSeparatedTagListBox(
                tags: draft.characterNames,
                onAddTag: viewModel.addCharacterName,
                onUpdateTag: viewModel.updateCharacterName,
                onRemoveTag: viewModel.removeCharacterName,
                onSearchTags: (query) =>
                    viewModel.searchTags(query, categories: const [3, 4]),
                hintText: 'Ex: character_name',
                entryIcon: Icons.badge_outlined,
                inputIcon: Icons.person_outline,
              ),
              const SizedBox(height: 24),
              Text(
                'Body Types & Species',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'One listed body type per visible character, listed options are mutually exclusive.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final bodyType in BodyType.values)
                    FilterChip(
                      label: Text(bodyType.label),
                      selected: draft.selectedBodyTypes.contains(bodyType),
                      onSelected: (_) => viewModel.toggleBodyType(bodyType),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SpaceSeparatedTagListBox(
                tags: draft.speciesTags,
                onAddTag: viewModel.addSpeciesTag,
                onUpdateTag: viewModel.updateSpeciesTag,
                onRemoveTag: viewModel.removeSpeciesTag,
                onSearchTags: (query) =>
                    viewModel.searchTags(query, categories: const [5]),
                hintText: 'Ex: bear dragon hyena rat newt etc.',
                entryIcon: Icons.pets_outlined,
                inputIcon: Icons.add,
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
                    onPressed: viewModel.canProceedFromCharacters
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
          ),
        ),
      ],
    );
  }
}
