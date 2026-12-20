import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';

class RegionalDexNotesTab extends StatefulWidget {
  final String dexId;
  final String dexName;
  final String initialNotes;
  final ValueChanged<String> onNotesChanged;

  const RegionalDexNotesTab({
    super.key,
    required this.dexId,
    required this.dexName,
    required this.initialNotes,
    required this.onNotesChanged,
  });

  @override
  State<RegionalDexNotesTab> createState() => _RegionalDexNotesTabState();
}

class _RegionalDexNotesTabState extends State<RegionalDexNotesTab> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNotes);
  }

  @override
  void didUpdateWidget(covariant RegionalDexNotesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dexId != widget.dexId) {
      _controller.text = widget.initialNotes;
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text;
    final lineCount = text.isEmpty ? 0 : '\n'.allMatches(text).length + 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                color: AppColors.accent,
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Notes for ${widget.dexName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${text.length} chars • $lineCount lines',
                style: TextStyle(color: Colors.grey[400], fontSize: 11),
              ),
              if (text.isNotEmpty) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    _controller.clear();
                    setState(() {});
                    widget.onNotesChanged('');
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Clear',
                    style: TextStyle(color: Colors.redAccent, fontSize: 11),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.5,
                ),
                decoration: InputDecoration(
                  hintText:
                      'Jot down route themes, starter plans, missing types, gym rosters, or regional lore...\n\nNotes auto-save automatically.',
                  hintStyle: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 13,
                    height: 1.5,
                  ),
                  contentPadding: const EdgeInsets.all(14),
                  border: InputBorder.none,
                ),
                onChanged: (val) {
                  setState(() {});
                  widget.onNotesChanged(val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
