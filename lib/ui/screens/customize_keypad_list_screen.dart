import 'package:flutter/material.dart';
import '../../models/keypad_models.dart';
import '../../state/app_controller.dart';
import 'customize_keypad_edit_screen.dart';

class CustomizeKeypadListScreen extends StatefulWidget {
  final AppController controller;

  const CustomizeKeypadListScreen({super.key, required this.controller});

  @override
  State<CustomizeKeypadListScreen> createState() =>
      _CustomizeKeypadListScreenState();
}

class _CustomizeKeypadListScreenState extends State<CustomizeKeypadListScreen> {
  late List<KeypadPageConfig> _list;

  @override
  void initState() {
    super.initState();
    _list = List<KeypadPageConfig>.from(widget.controller.keypads);
  }

  Future<void> _save() async {
    await widget.controller.updateKeypads(_list);
  }

  Future<void> _createNew({KeypadPageConfig? copyFrom}) async {
    final baseCells = copyFrom != null && copyFrom.cells.length == 20
        ? List<KeypadCell>.from(copyFrom.cells)
        : List<KeypadCell>.from(KeypadActionCatalog.defaultKeypads().first.cells);

    final created = KeypadPageConfig(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: copyFrom != null ? '${copyFrom.name} Copy' : 'CustomKeypad',
      kind: BuiltInPadKind.custom,
      enabled: true,
      isBuiltIn: false,
      primaryColumns: copyFrom?.primaryColumns ?? 3,
      cells: baseCells,
    );

    final edited = await Navigator.of(context).push<KeypadPageConfig>(
      MaterialPageRoute(
        builder: (_) => CustomizeKeypadEditScreen(
          controller: widget.controller,
          initialConfig: created,
        ),
      ),
    );
    if (edited != null) {
      setState(() => _list.add(edited));
      await _save();
    }
  }

  Future<void> _editKeypad(int index) async {
    final kp = _list[index];
    if (kp.isBuiltIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Built-in keypads cannot be edited directly. Use "Create a new Copy" instead.'),
        ),
      );
      return;
    }
    final edited = await Navigator.of(context).push<KeypadPageConfig>(
      MaterialPageRoute(
        builder: (_) => CustomizeKeypadEditScreen(
          controller: widget.controller,
          initialConfig: kp,
        ),
      ),
    );
    if (edited != null) {
      setState(() => _list[index] = edited);
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Customize Keypad'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help),
            onPressed: () => showDialog(
              context: context,
              builder: (helpCtx) => AlertDialog(
                title: const Text('Customizing Keypad'),
                content: const Text(
                  '• Drag items to reorder swipeable keypads.\n'
                  '• Toggle checkboxes to show or hide keypads.\n'
                  '• Tap + to create a custom keypad or copy an existing one via ... menu.',
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.of(helpCtx).pop(),
                      child: const Text('OK')),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: theme.readableAccent,
        foregroundColor: theme.readableAccentForeground,
        onPressed: () => _createNew(),
        child: const Icon(Icons.add),
      ),
      body: ReorderableListView.builder(
        itemCount: _list.length,
        onReorderItem: (oldIndex, newIndex) async {
          setState(() {
            final item = _list.removeAt(oldIndex);
            _list.insert(newIndex, item);
          });
          await _save();
        },
        itemBuilder: (ctx, i) {
          final kp = _list[i];
          return ListTile(
            key: ValueKey(kp.id),
            leading: const Icon(Icons.dialpad, size: 28, color: Colors.grey),
            title: Text(kp.name),
            subtitle: kp.isBuiltIn
                ? const Text('Built-in', style: TextStyle(fontSize: 12))
                : const Text('Custom', style: TextStyle(fontSize: 12)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (act) async {
                    if (act == 'edit') {
                      await _editKeypad(i);
                    } else if (act == 'copy') {
                      await _createNew(copyFrom: kp);
                    } else if (act == 'delete') {
                      setState(() => _list.removeAt(i));
                      await _save();
                    }
                  },
                  itemBuilder: (_) => [
                    if (!kp.isBuiltIn)
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (kp.cells.length == 20)
                      const PopupMenuItem(
                          value: 'copy', child: Text('Create a new Copy')),
                    if (!kp.isBuiltIn)
                      const PopupMenuItem(
                          value: 'delete', child: Text('Delete')),
                  ],
                ),
                Checkbox(
                  value: kp.enabled,
                  activeColor: theme.readableAccent,
                  checkColor: theme.readableAccentForeground,
                  onChanged: (val) async {
                    setState(() {
                      _list[i] = kp.copyWith(enabled: val ?? true);
                    });
                    await _save();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
