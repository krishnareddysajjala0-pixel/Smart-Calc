import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../engine/calc_engine.dart';
import '../../engine/currency_converter.dart';
import '../../models/app_settings.dart';
import '../../state/app_controller.dart';

/// Opens a searchable currency picker that sets both [displayCurrencyCode]
/// and its matching regional number grouping format.
Future<void> showCurrencyFormatPickerSheet(
  BuildContext context,
  AppController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _CurrencyPickerSheet(controller: controller),
  );
}

class _CurrencyPickerSheet extends StatefulWidget {
  final AppController controller;

  const _CurrencyPickerSheet({required this.controller});

  @override
  State<_CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<_CurrencyPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectCurrency(String code) async {
    final s = widget.controller.settings;
    final nextFmt = code.isEmpty
        ? ResultDisplayFormat.commaDot
        : CurrencyConverterEngine.displayFormatForCurrency(code);
    await widget.controller.updateSettings(
      s.copyWith(
        displayCurrencyCode: code,
        resultDisplayFormat: nextFmt,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;
    final activeCode = settings.displayCurrencyCode.toUpperCase();
    final all = CurrencyConverterEngine.orderedForSelection();
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all.where((c) {
            return c.code.toLowerCase().contains(q) ||
                c.description.toLowerCase().contains(q) ||
                c.symbol.toLowerCase().contains(q);
          }).toList();

    final showPlainOption = q.isEmpty ||
        'plain'.contains(q) ||
        'none'.contains(q) ||
        'no symbol'.contains(q);

    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Scaffold(
        key: const Key('currency_picker_sheet'),
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text('Select Currency & Format'),
          elevation: 0,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                key: const Key('currency_search_field'),
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search currency (Rupee, INR, USD, EUR...)',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                children: [
                  if (showPlainOption)
                    ListTile(
                      key: const Key('currency_option_none'),
                      leading: CircleAvatar(
                        backgroundColor: Colors.grey.withAlpha(30),
                        child: const Text(
                          '123',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: const Text('Plain Numbers (No currency symbol)'),
                      subtitle: const Text('Sample: 1,234,567.89'),
                      trailing: activeCode.isEmpty
                          ? const Icon(Icons.check_circle,
                              color: Color(0xFFFF9500))
                          : null,
                      onTap: () => _selectCurrency(''),
                    ),
                  ...filtered.map((c) {
                    final selected = activeCode == c.code.toUpperCase();
                    final sampleFmt =
                        CurrencyConverterEngine.displayFormatForCurrency(c.code);
                    final sampleStr = CalcEngine.formatNumber(
                      1234567.89,
                      settings.copyWith(
                        displayCurrencyCode: c.code,
                        resultDisplayFormat: sampleFmt,
                        decimalPlaces: 2,
                      ),
                    );
                    return ListTile(
                      key: Key('currency_option_${c.code}'),
                      leading: CircleAvatar(
                        backgroundColor: selected
                            ? const Color(0xFFFF9500).withAlpha(38)
                            : Colors.grey.withAlpha(24),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              c.symbol.length <= 3 ? c.symbol : c.code,
                              style: TextStyle(
                                fontSize: c.symbol.length <= 2 ? 17 : 12,
                                fontWeight: FontWeight.w800,
                                color: selected
                                    ? const Color(0xFFE67E00)
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                      title: Text(
                        kIsWeb
                            ? '${c.code} — ${c.description}'
                            : '${c.flag}  ${c.code} — ${c.description}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      subtitle: Text('Format: $sampleStr'),
                      trailing: selected
                          ? const Icon(Icons.check_circle,
                              color: Color(0xFFFF9500))
                          : null,
                      onTap: () => _selectCurrency(c.code),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
