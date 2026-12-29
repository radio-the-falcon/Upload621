import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:upload621/domain/models/tag_search_result.dart';

/// A card containing single-line tag entries and an input that adds a new
/// entry whenever Space or Enter is pressed, with optional live API tag search.
class SpaceSeparatedTagListBox extends StatefulWidget {
  const SpaceSeparatedTagListBox({
    super.key,
    required this.tags,
    required this.onAddTag,
    required this.onUpdateTag,
    required this.onRemoveTag,
    this.onSearchTags,
    this.onTextChanged,
    this.hintText = 'Type a tag and press Space to add...',
    this.entryIcon = Icons.label_outline,
    this.inputIcon = Icons.add,
    this.keyboardType,
    this.maxEntries,
    this.enabled = true,
    this.inputKey,
  });

  final List<String> tags;
  final ValueChanged<String> onAddTag;
  final void Function(int index, String newTag) onUpdateTag;
  final ValueChanged<int> onRemoveTag;
  final Future<List<TagSearchResult>> Function(String query)? onSearchTags;
  final ValueChanged<String>? onTextChanged;
  final String hintText;
  final IconData entryIcon;
  final IconData inputIcon;
  final TextInputType? keyboardType;
  final int? maxEntries;
  final bool enabled;
  final Key? inputKey;

  @override
  State<SpaceSeparatedTagListBox> createState() =>
      _SpaceSeparatedTagListBoxState();
}

class _SpaceSeparatedTagListBoxState extends State<SpaceSeparatedTagListBox> {
  static const Duration _searchDebounce = Duration(milliseconds: 450);

  late final TextEditingController _controller;
  late final FocusNode _inputFocusNode;
  final ScrollController _suggestionsScrollController = ScrollController();
  final GlobalKey _defaultInputKey = GlobalKey();
  final GlobalKey _suggestionsBoxKey = GlobalKey();

  Timer? _debounceTimer;
  List<TagSearchResult> _suggestions = const [];
  List<GlobalKey> _suggestionKeys = const [];
  int _highlightedIndex = -1;
  bool _isSearching = false;
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _inputFocusNode = FocusNode(onKeyEvent: _handleInputKeyEvent);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _suggestionsScrollController.dispose();
    _inputFocusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _scrollHighlightedIntoView() {
    if (_highlightedIndex < 0 || _highlightedIndex >= _suggestionKeys.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_suggestionsScrollController.hasClients) return;
      final itemContext = _suggestionKeys[_highlightedIndex].currentContext;
      if (itemContext == null) return;
      final renderObject = itemContext.findRenderObject();
      if (renderObject == null) return;
      final viewport = RenderAbstractViewport.maybeOf(renderObject);
      if (viewport == null) return;

      final position = _suggestionsScrollController.position;
      final revealTop = viewport.getOffsetToReveal(renderObject, 0.0).offset;
      final revealBottom = viewport.getOffsetToReveal(renderObject, 1.0).offset;

      double? targetOffset;
      if (position.pixels > revealTop) {
        targetOffset = revealTop;
      } else if (position.pixels < revealBottom) {
        targetOffset = revealBottom;
      }

      if (targetOffset != null) {
        final clamped = targetOffset.clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
        _suggestionsScrollController.animateTo(
          clamped,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      }
    });
  }

  KeyEventResult _handleInputKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    if (_suggestions.isEmpty) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _highlightedIndex = (_highlightedIndex + 1) % _suggestions.length;
      });
      _scrollHighlightedIntoView();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() {
        _highlightedIndex = _highlightedIndex <= 0
            ? _suggestions.length - 1
            : _highlightedIndex - 1;
      });
      _scrollHighlightedIntoView();
      return KeyEventResult.handled;
    }

    if (event is KeyDownEvent &&
        _highlightedIndex >= 0 &&
        _highlightedIndex < _suggestions.length &&
        (event.logicalKey == LogicalKeyboardKey.space ||
            event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      _selectSuggestion(_suggestions[_highlightedIndex]);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _clearSuggestions() {
    _debounceTimer?.cancel();
    _searchGeneration++;
    if (_suggestions.isNotEmpty || _isSearching || _highlightedIndex != -1) {
      setState(() {
        _suggestions = const [];
        _suggestionKeys = const [];
        _highlightedIndex = -1;
        _isSearching = false;
      });
    }
  }

  void _scheduleSearch(String query) {
    final searchFn = widget.onSearchTags;
    if (searchFn == null) return;

    _debounceTimer?.cancel();
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      _clearSuggestions();
      return;
    }

    final gen = ++_searchGeneration;
    _debounceTimer = Timer(_searchDebounce, () async {
      if (!mounted || gen != _searchGeneration) return;
      setState(() => _isSearching = true);

      final results = await searchFn(trimmed);
      if (!mounted || gen != _searchGeneration) return;

      setState(() {
        _suggestions = results;
        _suggestionKeys = List.generate(results.length, (_) => GlobalKey());
        _highlightedIndex = -1;
        _isSearching = false;
      });
      if (results.isNotEmpty) {
        _scrollSuggestionsBoxIntoView();
      }
    });
  }

  void _scrollSuggestionsBoxIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final boxContext = _suggestionsBoxKey.currentContext;
      if (boxContext != null) {
        Scrollable.ensureVisible(
          boxContext,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  void _handleChanged(String value) {
    if (!value.contains(' ')) {
      widget.onTextChanged?.call(value);
      _scheduleSearch(value);
      return;
    }

    if (_highlightedIndex >= 0 && _highlightedIndex < _suggestions.length) {
      _selectSuggestion(_suggestions[_highlightedIndex]);
      return;
    }

    final endsWithSpace = value.endsWith(' ');
    final parts = value.split(RegExp(r'\s+'));
    final toCommit = endsWithSpace ? parts : parts.sublist(0, parts.length - 1);

    for (final part in toCommit) {
      widget.onAddTag(part);
    }

    final remainder = endsWithSpace ? '' : parts.last;
    _controller.value = TextEditingValue(
      text: remainder,
      selection: TextSelection.collapsed(offset: remainder.length),
    );
    widget.onTextChanged?.call(remainder);
    _scheduleSearch(remainder);
  }

  void _focusInputAfterBuild() {
    _inputFocusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final atLimit =
          widget.maxEntries != null && widget.tags.length >= widget.maxEntries!;
      if (!atLimit) {
        _inputFocusNode.requestFocus();
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
        final inputContext = _inputFocusNode.context;
        if (inputContext != null) {
          Scrollable.ensureVisible(
            inputContext,
            duration: const Duration(milliseconds: 100),
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        }
      }
    });
  }

  void _commitPending() {
    if (_highlightedIndex >= 0 && _highlightedIndex < _suggestions.length) {
      _selectSuggestion(_suggestions[_highlightedIndex]);
      return;
    }

    _clearSuggestions();
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      for (final part in text.split(RegExp(r'\s+'))) {
        widget.onAddTag(part);
      }
      _controller.value = TextEditingValue.empty;
    }

    final willBeAtLimit =
        widget.maxEntries != null &&
        widget.tags.length + (text.isEmpty ? 0 : 1) >= widget.maxEntries!;
    if (!willBeAtLimit) {
      _focusInputAfterBuild();
    }
  }

  void _selectSuggestion(TagSearchResult suggestion) {
    _clearSuggestions();
    widget.onAddTag(suggestion.name);
    _controller.value = TextEditingValue.empty;

    final willBeAtLimit =
        widget.maxEntries != null &&
        widget.tags.length + 1 >= widget.maxEntries!;
    if (!willBeAtLimit) {
      _focusInputAfterBuild();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final atLimit =
        widget.maxEntries != null && widget.tags.length >= widget.maxEntries!;

    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.5,
      child: IgnorePointer(
        ignoring: !widget.enabled,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < widget.tags.length; i++) ...[
                  _TagEntryRow(
                    key: ValueKey('tag_row_$i'),
                    tag: widget.tags[i],
                    icon: widget.entryIcon,
                    onSave: (updated) => widget.onUpdateTag(i, updated),
                    onRemove: () => widget.onRemoveTag(i),
                  ),
                  const SizedBox(height: 6),
                ],
                if (!atLimit)
                  TextField(
                    key: widget.inputKey ?? _defaultInputKey,
                    controller: _controller,
                    focusNode: _inputFocusNode,
                    enabled: widget.enabled,
                    maxLines: 1,
                    keyboardType: widget.keyboardType,
                    textInputAction: TextInputAction.none,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: widget.hintText,
                      prefixIcon: Icon(widget.inputIcon, size: 20),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                    onChanged: _handleChanged,
                    onSubmitted: (_) => _commitPending(),
                  ),
                if (_suggestions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    key: _suggestionsBoxKey,
                    constraints: const BoxConstraints(maxHeight: 200),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A1728),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: SingleChildScrollView(
                      controller: _suggestionsScrollController,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            var index = 0;
                            index < _suggestions.length;
                            index++
                          ) ...[
                            if (index > 0)
                              Divider(
                                height: 1,
                                color: Colors.white.withValues(alpha: 0.06),
                              ),
                            Builder(
                              builder: (context) {
                                final item = _suggestions[index];
                                final isHighlighted =
                                    index == _highlightedIndex;
                                return InkWell(
                                  key: _suggestionKeys[index],
                                  onTap: () => _selectSuggestion(item),
                                  child: Container(
                                    color: isHighlighted
                                        ? colorScheme.primary.withValues(
                                            alpha: 0.16,
                                          )
                                        : null,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: isHighlighted
                                                      ? colorScheme.primary
                                                      : null,
                                                  fontWeight: isHighlighted
                                                      ? FontWeight.w600
                                                      : null,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          item.categoryLabel,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: colorScheme.secondary,
                                              ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          item.formattedCount,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: colorScheme.onSurface
                                                    .withValues(alpha: 0.7),
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagEntryRow extends StatefulWidget {
  const _TagEntryRow({
    super.key,
    required this.tag,
    required this.icon,
    required this.onSave,
    required this.onRemove,
  });

  final String tag;
  final IconData icon;
  final ValueChanged<String> onSave;
  final VoidCallback onRemove;

  @override
  State<_TagEntryRow> createState() => _TagEntryRowState();
}

class _TagEntryRowState extends State<_TagEntryRow> {
  bool _isEditing = false;
  late final TextEditingController _editController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _editController = TextEditingController(text: widget.tag);
    _focusNode = FocusNode()..addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant _TagEntryRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && widget.tag != oldWidget.tag) {
      _editController.text = widget.tag;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    _editController.dispose();
    super.dispose();
  }

  void _startEditing() {
    setState(() {
      _isEditing = true;
      _editController.text = widget.tag;
      _editController.selection = TextSelection.collapsed(
        offset: _editController.text.length,
      );
    });
    _focusNode.requestFocus();
  }

  void _commitEdit() {
    if (!_isEditing) return;
    final newValue = _editController.text;
    setState(() => _isEditing = false);
    widget.onSave(newValue);
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus && _isEditing) {
      _commitEdit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F223A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _isEditing
              ? colorScheme.primary.withValues(alpha: 0.7)
              : Colors.white.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          Icon(widget.icon, size: 16, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: _isEditing
                ? TextField(
                    controller: _editController,
                    focusNode: _focusNode,
                    maxLines: 1,
                    textInputAction: TextInputAction.done,
                    style: Theme.of(context).textTheme.bodyMedium,
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.symmetric(vertical: 4),
                    ),
                    onSubmitted: (_) => _commitEdit(),
                  )
                : InkWell(
                    onTap: _startEditing,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        widget.tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
          ),
          if (_isEditing)
            InkWell(
              onTap: _commitEdit,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(Icons.check, size: 16, color: colorScheme.primary),
              ),
            )
          else
            InkWell(
              onTap: widget.onRemove,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.close,
                  size: 16,
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
