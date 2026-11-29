import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../engine/js_interpreter.dart';
import '../../models/note_models.dart';
import '../../state/app_controller.dart';

class UserExtensionsScreen extends StatefulWidget {
  final AppController controller;
  final int initialTab;

  const UserExtensionsScreen({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  @override
  State<UserExtensionsScreen> createState() => _UserExtensionsScreenState();
}

class _UserExtensionsScreenState extends State<UserExtensionsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('User extensions'),
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          labelColor: Color(theme.actionBarText),
          unselectedLabelColor: Color(theme.actionBarText).withAlpha(180),
          indicatorColor: Color(theme.actionBarText),
          tabs: const [
            Tab(text: 'Constants'),
            Tab(text: 'Actions'),
            Tab(text: 'Functions'),
            Tab(text: 'Lists'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: theme.readableAccent,
        foregroundColor: theme.readableAccentForeground,
        onPressed: () {
          switch (_tabCtrl.index) {
            case 0:
              _editConstant();
              break;
            case 1:
              _editAction();
              break;
            case 2:
              _editFunction();
              break;
            case 3:
              _editUserList();
              break;
          }
        },
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        top: false,
        child: TabBarView(
          controller: _tabCtrl,
          children: [
            _buildConstantsTab(),
            _buildActionsTab(),
            _buildFunctionsTab(),
            _buildListsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildConstantsTab() {
    final list = widget.controller.userConstants;
    if (list.isEmpty) {
      return const Center(
          child: Text('No user defined constants. Tap + to create one.'));
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final c = list[i];
        return ListTile(
          leading: const Text('α',
              style: TextStyle(fontSize: 24, color: Colors.grey)),
          title: Text('${c.name} = ${c.value}'),
          trailing: PopupMenuButton<String>(
            onSelected: (act) async {
              if (act == 'edit') {
                await _editConstant(existing: c, index: i);
              } else if (act == 'delete') {
                final next = [...list]..removeAt(i);
                await widget.controller.saveUserConstants(next);
                setState(() {});
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editConstant({UserConstant? existing, int? index}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final valCtrl =
        TextEditingController(text: existing != null ? '${existing.value}' : '');

    String? nameError;
    String? valError;
    final saved = await showDialog<UserConstant>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'New Constant' : 'Edit Constant'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                onChanged: (_) {
                  if (nameError != null) setDlg(() => nameError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Constant Name',
                  hintText: 'e.g. TAX',
                  errorText: nameError,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: valCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: true),
                onChanged: (_) {
                  if (valError != null) setDlg(() => valError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Constant Value',
                  hintText: 'e.g. 0.08',
                  errorText: valError,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('CANCEL')),
            ElevatedButton(
              onPressed: () {
                final n = nameCtrl.text.trim();
                final rawVal = valCtrl.text.trim();
                final v = double.tryParse(rawVal);
                String? nextNameErr;
                String? nextValErr;
                if (n.isEmpty) {
                  nextNameErr = 'Constant name cannot be empty';
                } else if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(n)) {
                  nextNameErr = 'Start with a letter or _; use letters/digits/_';
                }
                if (rawVal.isEmpty) {
                  nextValErr = 'Value cannot be empty';
                } else if (v == null) {
                  nextValErr = 'Enter a valid number';
                }
                if (nextNameErr != null || nextValErr != null) {
                  setDlg(() {
                    nameError = nextNameErr;
                    valError = nextValErr;
                  });
                  return;
                }
                Navigator.of(ctx).pop(UserConstant(
                  id: existing?.id ??
                      DateTime.now().microsecondsSinceEpoch.toString(),
                  name: n,
                  value: v!,
                ));
              },
              child: const Text('SAVE'),
            ),
          ],
        ),
      ),
    );
    if (saved != null) {
      final next = [...widget.controller.userConstants];
      if (index != null) {
        next[index] = saved;
      } else {
        next.add(saved);
      }
      await widget.controller.saveUserConstants(next);
      setState(() {});
    }
  }

  Widget _buildActionsTab() {
    final list = widget.controller.userActions;
    if (list.isEmpty) {
      return const Center(
          child: Text('No user defined actions. Tap + to create one.'));
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final a = list[i];
        return ListTile(
          leading: const Icon(Icons.verified, color: Colors.grey),
          title: Text('${a.name} = ${a.value}'),
          trailing: PopupMenuButton<String>(
            onSelected: (act) async {
              if (act == 'edit') {
                await _editAction(existing: a, index: i);
              } else if (act == 'delete') {
                final next = [...list]..removeAt(i);
                await widget.controller.saveUserActions(next);
                setState(() {});
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editAction({UserAction? existing, int? index}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final valCtrl = TextEditingController(text: existing?.value ?? '');
    String? nameError;
    String? valError;
    final saved = await showDialog<UserAction>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'New Action' : 'Edit Action'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                onChanged: (_) {
                  if (nameError != null) setDlg(() => nameError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Action Name',
                  hintText: 'e.g. TAX',
                  errorText: nameError,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: valCtrl,
                onChanged: (_) {
                  if (valError != null) setDlg(() => valError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Action Value',
                  hintText: 'e.g. + 8%',
                  errorText: valError,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('CANCEL')),
            ElevatedButton(
              onPressed: () {
                final n = nameCtrl.text.trim();
                final v = valCtrl.text;
                if (n.isEmpty || v.trim().isEmpty) {
                  setDlg(() {
                    nameError = n.isEmpty ? 'Action name cannot be empty' : null;
                    valError =
                        v.trim().isEmpty ? 'Action value cannot be empty' : null;
                  });
                  return;
                }
                Navigator.of(ctx).pop(UserAction(
                  id: existing?.id ??
                      DateTime.now().microsecondsSinceEpoch.toString(),
                  name: n,
                  value: v,
                ));
              },
              child: const Text('SAVE'),
            ),
          ],
        ),
      ),
    );
    if (saved != null) {
      final next = [...widget.controller.userActions];
      if (index != null) {
        next[index] = saved;
      } else {
        next.add(saved);
      }
      await widget.controller.saveUserActions(next);
      setState(() {});
    }
  }

  Widget _buildFunctionsTab() {
    final list = widget.controller.userFunctions;
    if (list.isEmpty) {
      return const Center(
          child: Text('No user defined JS functions. Tap + to create one.'));
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final f = list[i];
        return ListTile(
          leading: const Icon(Icons.code, color: Colors.grey),
          title: Text(f.signature),
          subtitle: f.description.isNotEmpty ? Text(f.description) : null,
          trailing: PopupMenuButton<String>(
            onSelected: (act) async {
              if (act == 'edit') {
                await _editFunction(existing: f, index: i);
              } else if (act == 'delete') {
                final next = [...list]..removeAt(i);
                await widget.controller.saveUserFunctions(next);
                setState(() {});
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editFunction({UserFunction? existing, int? index}) async {
    final saved = await Navigator.of(context).push<UserFunction>(
      MaterialPageRoute(
        builder: (_) => _UserFunctionWizardScreen(
          controller: widget.controller,
          existing: existing,
        ),
      ),
    );
    if (saved != null) {
      final next = [...widget.controller.userFunctions];
      if (index != null) {
        next[index] = saved;
      } else {
        next.add(saved);
      }
      await widget.controller.saveUserFunctions(next);
      setState(() {});
    }
  }

  Widget _buildListsTab() {
    final lists = widget.controller.userLists;
    if (lists.isEmpty) {
      return const Center(
          child: Text('No user defined lists. Tap + to create one.'));
    }
    return ListView.separated(
      itemCount: lists.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final l = lists[i];
        return ListTile(
          leading: const Icon(Icons.list_alt, color: Colors.grey),
          title: Text(l.name),
          subtitle: Text('${l.items.length} items'),
          onTap: () => _editUserList(existing: l, index: i),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final next = [...lists]..removeAt(i);
              await widget.controller.saveUserLists(next);
              setState(() {});
            },
          ),
        );
      },
    );
  }

  Future<void> _editUserList({UserDefinedList? existing, int? index}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final items = List<UserListItem>.from(existing?.items ?? []);

    final saved = await showDialog<UserDefinedList>(
      context: context,
      builder: (ctx) {
        String? listNameError;
        return StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            title: Text(existing == null ? 'New List' : 'Edit List'),
            content: SizedBox(
              width: double.maxFinite,
              height: 360,
              child: Column(
                children: [
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (listNameError != null) {
                        setDlg(() => listNameError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'List Name',
                      errorText: listNameError,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text('Items',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const Spacer(),
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Item'),
                        onPressed: () async {
                          final lc = TextEditingController();
                          final vc = TextEditingController();
                          String? labelError;
                          String? valError;
                          final item = await showDialog<UserListItem>(
                            context: ctx,
                            builder: (ic) => StatefulBuilder(
                              builder: (ic, setItemDlg) => AlertDialog(
                                title: const Text('Add List Item'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextField(
                                        controller: lc,
                                        onChanged: (_) {
                                          if (labelError != null) {
                                            setItemDlg(() => labelError = null);
                                          }
                                        },
                                        decoration: InputDecoration(
                                            labelText: 'Label (e.g. 18% GST)',
                                            errorText: labelError)),
                                    TextField(
                                        controller: vc,
                                        onChanged: (_) {
                                          if (valError != null) {
                                            setItemDlg(() => valError = null);
                                          }
                                        },
                                        decoration: InputDecoration(
                                            labelText: 'Value (e.g. + 18%)',
                                            errorText: valError)),
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.of(ic).pop(),
                                      child: const Text('CANCEL')),
                                  ElevatedButton(
                                    onPressed: () {
                                      if (lc.text.trim().isEmpty ||
                                          vc.text.trim().isEmpty) {
                                        setItemDlg(() {
                                          labelError = lc.text.trim().isEmpty
                                              ? 'Label cannot be empty'
                                              : null;
                                          valError = vc.text.trim().isEmpty
                                              ? 'Value cannot be empty'
                                              : null;
                                        });
                                        return;
                                      }
                                      Navigator.of(ic).pop(UserListItem(
                                          label: lc.text.trim(),
                                          value: vc.text));
                                    },
                                    child: const Text('ADD'),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (item != null) setDlg(() => items.add(item));
                        },
                      ),
                    ],
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, idx) => ListTile(
                        dense: true,
                        title: Text(items[idx].label),
                        subtitle: Text(items[idx].value),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setDlg(() => items.removeAt(idx)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('CANCEL')),
              ElevatedButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) {
                    setDlg(() => listNameError = 'List name cannot be empty');
                    return;
                  }
                  Navigator.of(ctx).pop(UserDefinedList(
                    id: existing?.id ??
                        DateTime.now().microsecondsSinceEpoch.toString(),
                    name: nameCtrl.text.trim(),
                    items: items,
                  ));
                },
                child: const Text('SAVE'),
              ),
            ],
          ),
        );
      },
    );

    if (saved != null) {
      final next = [...widget.controller.userLists];
      if (index != null) {
        next[index] = saved;
      } else {
        next.add(saved);
      }
      await widget.controller.saveUserLists(next);
      setState(() {});
    }
  }
}

/// 4-Step User-Defined JS Function Wizard matching user_fuction_edit1..4.png.
class _UserFunctionWizardScreen extends StatefulWidget {
  final AppController controller;
  final UserFunction? existing;

  const _UserFunctionWizardScreen({
    required this.controller,
    this.existing,
  });

  @override
  State<_UserFunctionWizardScreen> createState() =>
      _UserFunctionWizardScreenState();
}

class _UserFunctionWizardScreenState extends State<_UserFunctionWizardScreen> {
  int _step = 0; // 0: Definition, 1: Parameters, 2: Code, 3: Test

  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _retDescCtrl;
  late int _paramCount;
  late List<TextEditingController> _paramNameCtrls;
  late List<TextEditingController> _paramDescCtrls;
  late TextEditingController _codeCtrl;
  late List<TextEditingController> _testArgCtrls;
  String _testOutput = '';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? 'bmi');
    _descCtrl = TextEditingController(text: e?.description ?? 'Calculate BMI');
    _retDescCtrl =
        TextEditingController(text: e?.returnDescription ?? 'Body mass index');
    _paramCount = e?.parameters.length ?? 2;

    _paramNameCtrls = List.generate(5, (i) {
      final def = i == 0 ? 'height' : (i == 1 ? 'weight' : 'p${i + 1}');
      return TextEditingController(
          text: (e != null && i < e.parameters.length)
              ? e.parameters[i].name
              : def);
    });
    _paramDescCtrls = List.generate(5, (i) {
      final def = i == 0 ? 'height (cm)' : (i == 1 ? 'weight (kg)' : '');
      return TextEditingController(
          text: (e != null && i < e.parameters.length)
              ? e.parameters[i].description
              : def);
    });
    _codeCtrl = TextEditingController(
      text: e?.bodyCode ??
          'var h = val(height) / 100;\nvar w = val(weight);\nreturn w / (h * h);',
    );
    _testArgCtrls = List.generate(
        5, (i) => TextEditingController(text: i == 0 ? '178' : '70'));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _retDescCtrl.dispose();
    for (final c in _paramNameCtrls) {
      c.dispose();
    }
    for (final c in _paramDescCtrls) {
      c.dispose();
    }
    _codeCtrl.dispose();
    for (final c in _testArgCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _runTest() {
    final paramNames = List.generate(
        _paramCount, (i) => _paramNameCtrls[i].text.trim());
    final args = List.generate(_paramCount, (i) {
      final v = double.tryParse(_testArgCtrls[i].text.trim()) ?? 0.0;
      return JsArgValue(numericValue: v);
    });

    final interp = JsInterpreter(
      lineValues: const [],
      toRad: (x) => x * math.pi / 180.0,
      fromRad: (x) => x * 180.0 / math.pi,
    );
    try {
      final res = interp.executeFunction(
        bodyCode: _codeCtrl.text,
        paramNames: paramNames,
        args: args,
      );
      setState(() {
        _testOutput = res != null ? res.toStringAsFixed(7) : 'Error / null';
      });
    } catch (err) {
      setState(() => _testOutput = 'Error: $err');
    }
  }

  void _complete() {
    final fnName = _nameCtrl.text.trim();
    final idRegex = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$');
    if (!idRegex.hasMatch(fnName)) {
      setState(() => _step = 0);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(fnName.isEmpty
              ? 'Function name cannot be empty.'
              : 'Function name must start with a letter or _ and contain only letters/digits/_.'),
        ),
      );
      return;
    }
    final params = List.generate(
      _paramCount,
      (i) => UserFunctionParam(
        name: _paramNameCtrls[i].text.trim(),
        description: _paramDescCtrls[i].text.trim(),
      ),
    );
    for (int i = 0; i < params.length; i++) {
      if (!idRegex.hasMatch(params[i].name)) {
        setState(() => _step = 1);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Parameter ${i + 1} must have a valid identifier name.'),
          ),
        );
        return;
      }
    }
    if (_codeCtrl.text.trim().isEmpty) {
      setState(() => _step = 2);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Function code body cannot be empty.')),
      );
      return;
    }
    Navigator.of(context).pop(UserFunction(
      id: widget.existing?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: fnName,
      description: _descCtrl.text.trim(),
      returnDescription: _retDescCtrl.text.trim(),
      parameters: params,
      bodyCode: _codeCtrl.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    final steps = ['Definition', 'Parameters', 'Code', 'Test'];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('User Defined Function'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
        children: [
          // Stepper indicator bar matching user_fuction_edit1..4.png
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey.shade300)),
            ),
            child: Row(
              children: List.generate(steps.length, (i) {
                final done = i < _step;
                final active = i == _step;
                return Expanded(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: (done || active)
                            ? theme.readableAccent
                            : Theme.of(context).colorScheme.outline,
                        child: done
                            ? Icon(Icons.check,
                                size: 14,
                                color: theme.readableAccentForeground)
                            : Text('${i + 1}',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: active
                                        ? theme.readableAccentForeground
                                        : Colors.white)),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          steps[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildStepBody(theme),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                if (_step > 0)
                  TextButton.icon(
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('BACK'),
                    onPressed: () => setState(() => _step--),
                  ),
                const Spacer(),
                if (_step < 3)
                  TextButton(
                    onPressed: () => setState(() => _step++),
                    child: const Row(
                      children: [
                        Text('NEXT'),
                        Icon(Icons.chevron_right),
                      ],
                    ),
                  )
                else
                  ElevatedButton(
                    onPressed: _complete,
                    child: const Text('COMPLETE'),
                  ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildStepBody(dynamic theme) {
    switch (_step) {
      case 0:
        return Column(
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Function Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              decoration:
                  const InputDecoration(labelText: 'Description of Function'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _paramCount,
              decoration:
                  const InputDecoration(labelText: 'Number of Parameters'),
              items: List.generate(
                6,
                (i) => DropdownMenuItem(value: i, child: Text('$i')),
              ),
              onChanged: (v) {
                if (v != null) setState(() => _paramCount = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _retDescCtrl,
              decoration: const InputDecoration(
                  labelText: 'Description of Return Value'),
            ),
          ],
        );
      case 1:
        if (_paramCount == 0) {
          return const Center(child: Text('No parameters configured.'));
        }
        return Column(
          children: List.generate(_paramCount, (i) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${i + 1}${_ord(i + 1)} parameter',
                      style: TextStyle(color: Colors.grey.shade600)),
                  Row(
                    children: [
                      Expanded(
                        flex: 1,
                        child: TextField(controller: _paramNameCtrls[i]),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _paramDescCtrls[i],
                          decoration:
                              const InputDecoration(hintText: 'Description'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        );
      case 2:
        final paramSig = List.generate(
                _paramCount, (i) => _paramNameCtrls[i].text.trim())
            .join(', ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'function ${_nameCtrl.text.trim()}($paramSig) {',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 15,
                color: Color(0xFF1976D2),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _codeCtrl,
              maxLines: 12,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Write JavaScript body using val(x), vals(x,y), Math...',
              ),
            ),
            const SizedBox(height: 6),
            const Text('}',
                style: TextStyle(fontFamily: 'monospace', fontSize: 15)),
          ],
        );
      default:
        return Column(
          children: [
            for (int i = 0; i < _paramCount; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _testArgCtrls[i],
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true, signed: true),
                  decoration: InputDecoration(
                    labelText:
                        '${i + 1}${_ord(i + 1)} argument (${_paramNameCtrls[i].text})',
                  ),
                ),
              ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_testOutput.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade700,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Text(
                      _testOutput,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                const SizedBox(width: 16),
                FloatingActionButton(
                  onPressed: _runTest,
                  child: const Icon(Icons.play_arrow),
                ),
              ],
            ),
          ],
        );
    }
  }

  String _ord(int n) => switch (n) {
        1 => 'st',
        2 => 'nd',
        3 => 'rd',
        _ => 'th',
      };
}
