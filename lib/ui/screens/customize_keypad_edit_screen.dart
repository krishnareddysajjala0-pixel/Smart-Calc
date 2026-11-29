import 'package:flutter/material.dart';
import '../../models/keypad_models.dart';
import '../../state/app_controller.dart';

class CustomizeKeypadEditScreen extends StatefulWidget {
  final AppController controller;
  final KeypadPageConfig initialConfig;

  const CustomizeKeypadEditScreen({
    super.key,
    required this.controller,
    required this.initialConfig,
  });

  @override
  State<CustomizeKeypadEditScreen> createState() =>
      _CustomizeKeypadEditScreenState();
}

class _CustomizeKeypadEditScreenState extends State<CustomizeKeypadEditScreen> {
  late TextEditingController _nameCtrl;
  late List<KeypadCell> _cells;
  late int _primaryCols;
  int _selectedIdx = 16;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialConfig.name);
    _cells = List<KeypadCell>.from(widget.initialConfig.cells);
    while (_cells.length < 20) {
      _cells.add(const KeypadCell());
    }
    _primaryCols = widget.initialConfig.primaryColumns;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _assignSlot(String slot) async {
    final standard = KeypadActionCatalog.allStandardActions;
    final customActions = <KeypadAction>[
      ...widget.controller.userConstants.map((c) => KeypadAction(
            id: 'uconst_${c.id}',
            label: c.name,
            insertValue: c.name,
            type: KeypadActionType.insertText,
            category: 'Others',
          )),
      ...widget.controller.userActions.map((a) => KeypadAction(
            id: 'uact_${a.id}',
            label: a.name,
            insertValue: a.value,
            type: KeypadActionType.insertText,
            category: 'Others',
          )),
      ...widget.controller.userFunctions.map((f) => KeypadAction(
            id: 'ufn_${f.id}',
            label: f.name,
            insertValue: f.name,
            type: KeypadActionType.insertFunction,
            category: 'Others',
          )),
    ];

    final all = [...standard, ...customActions];
    final categories = [
      'Number',
      'Operator',
      'Bitwise Operation',
      'Mathematical Function',
      'Trigonometric Function',
      'Command',
      'Others',
    ];

    final result = await showDialog<_AssignPickResult>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Select Button Action'),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: ListView(
            children: categories.map((cat) {
              final items = all.where((a) => a.category == cat).toList();
              return ExpansionTile(
                title: Text(cat,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                children: items
                    .map((a) => ListTile(
                          dense: true,
                          title: Text(a.label),
                          subtitle: a.insertValue.trim().isNotEmpty &&
                                  a.insertValue != a.label
                              ? Text(a.insertValue.trim())
                              : null,
                          onTap: () => Navigator.of(ctx)
                              .pop(_AssignPickResult(action: a)),
                        ))
                    .toList(),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('CANCEL'),
          ),
          if (slot != 'main')
            TextButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(const _AssignPickResult(unassign: true)),
              child: const Text('UNASSIGN'),
            ),
        ],
      ),
    );

    if (result == null) return;
    final cur = _cells[_selectedIdx];
    setState(() {
      if (result.unassign) {
        _cells[_selectedIdx] = cur.copyWith(
          clearSub1: slot == 'sub1',
          clearSub2: slot == 'sub2',
        );
      } else if (result.action != null) {
        _cells[_selectedIdx] = cur.copyWith(
          main: slot == 'main' ? result.action : null,
          sub1: slot == 'sub1' ? result.action : null,
          sub2: slot == 'sub2' ? result.action : null,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final selectedCell = _cells[_selectedIdx];

    Widget slotBox(String title, String slotKey, KeypadAction? action) {
      return Column(
        children: [
          Text(title,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          InkWell(
            onTap: () => _assignSlot(slotKey),
            child: Container(
              width: 78,
              height: 78,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                boxShadow: const [
                  BoxShadow(
                      color: Colors.black12, blurRadius: 2, offset: Offset(0, 1))
                ],
              ),
              child: Text(
                action?.label ?? '-',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Edit Keypad'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Save Keypad',
            onPressed: () {
              final name = _nameCtrl.text.trim();
              if (name.isEmpty) {
                setState(() => _nameError = 'Keypad name cannot be empty');
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a keypad name')),
                );
                return;
              }
              Navigator.of(context).pop(
                widget.initialConfig.copyWith(
                  name: name,
                  primaryColumns: _primaryCols,
                  cells: _cells,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: TextField(
              controller: _nameCtrl,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: 'Keypad Name',
                errorText: _nameError,
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: theme.readableAccent, width: 2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              slotBox('Sub1', 'sub1', selectedCell.sub1),
              const SizedBox(width: 4),
              slotBox('Main', 'main', selectedCell.main),
              const SizedBox(width: 4),
              slotBox('Sub2', 'sub2', selectedCell.sub2),
            ],
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                const Text('Boundary', style: TextStyle(fontSize: 12)),
                Expanded(
                  child: Slider(
                    value: _primaryCols.toDouble(),
                    min: 0,
                    max: 5,
                    divisions: 5,
                    activeColor: theme.readableAccent,
                    onChanged: (v) => setState(() => _primaryCols = v.round()),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 250,
            child: Column(
              children: List.generate(4, (r) {
                return Expanded(
                  child: Row(
                    children: List.generate(5, (c) {
                      final idx = r * 5 + c;
                      final cell = _cells[idx];
                      final isSel = idx == _selectedIdx;
                      final isPrim = c < _primaryCols;
                      return Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _selectedIdx = idx),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSel
                                  ? const Color(0xFF29B6F6)
                                  : (isPrim
                                      ? Colors.white
                                      : const Color(0xFFCFD8DC)),
                              border: Border.all(
                                  color: Colors.grey.shade400, width: 0.5),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    cell.sub1?.label ?? '',
                                    style: const TextStyle(
                                        fontSize: 9, color: Colors.black87),
                                  ),
                                ),
                                Text(
                                  cell.main?.label ?? '',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Text(
                                    cell.sub2?.label ?? '',
                                    style: const TextStyle(
                                        fontSize: 9, color: Colors.black87),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _AssignPickResult {
  final KeypadAction? action;
  final bool unassign;

  const _AssignPickResult({this.action, this.unassign = false});
}
