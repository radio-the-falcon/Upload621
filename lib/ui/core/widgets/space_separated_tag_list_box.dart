import 'package:flutter/material.dart';

/// A card containing single-line tag entries and an input that adds a new
/// entry whenever Space or Enter is pressed.
class SpaceSeparatedTagListBox extends StatefulWidget {
  const SpaceSeparatedTagListBox({
    super.key,
    required this.tags,
    required this.onAddTag,
    required this.onUpdateTag,
    required this.onRemoveTag,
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
  late final TextEditingController _controller;
  late final FocusNode _inputFocusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _inputFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _inputFocusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleChanged(String value) {
    if (!value.contains(' ')) return;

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
  }

  void _commitPending() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      for (final part in text.split(RegExp(r'\s+'))) {
        widget.onAddTag(part);
      }
      _controller.clear();
    }

    final willBeAtLimit = widget.maxEntries != null &&
        widget.tags.length + (text.isEmpty ? 0 : 1) >= widget.maxEntries!;
    if (!willBeAtLimit) {
      _inputFocusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    tag: widget.tags[i],
                    icon: widget.entryIcon,
                    onSave: (updated) => widget.onUpdateTag(i, updated),
                    onRemove: () => widget.onRemoveTag(i),
                  ),
                  const SizedBox(height: 6),
                ],
                if (!atLimit)
                  TextField(
                    key: widget.inputKey,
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
                    ),
                    onChanged: _handleChanged,
                    onSubmitted: (_) => _commitPending(),
                  ),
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
          Icon(
            widget.icon,
            size: 16,
            color: colorScheme.primary,
          ),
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
                child: Icon(
                  Icons.check,
                  size: 16,
                  color: colorScheme.primary,
                ),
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
