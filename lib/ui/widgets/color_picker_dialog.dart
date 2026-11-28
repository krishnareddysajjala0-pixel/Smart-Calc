import 'package:flutter/material.dart';

class ColorPickerDialog extends StatefulWidget {
  final String title;
  final int initialColor;

  const ColorPickerDialog({
    super.key,
    required this.title,
    required this.initialColor,
  });

  @override
  State<ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<ColorPickerDialog> {
  late Color _color;
  late TextEditingController _hexController;

  static const List<Color> _swatches = [
    Color(0xFFFFFFFF),
    Color(0xFFF6F8FC),
    Color(0xFFE2E8F3),
    Color(0xFF9E9E9E),
    Color(0xFF424242),
    Color(0xFF1E293B),
    Color(0xFF0F172A),
    Color(0xFF000000),
    Color(0xFF283593),
    Color(0xFF1A237E),
    Color(0xFF3949AB),
    Color(0xFF312E81),
    Color(0xFF00B8D4),
    Color(0xFF38BDF8),
    Color(0xFF0288D1),
    Color(0xFF1976D2),
    Color(0xFF00897B),
    Color(0xFF00796B),
    Color(0xFF2E7D32),
    Color(0xFFA3E635),
    Color(0xFF689F38),
    Color(0xFFF57C00),
    Color(0xFFE11D48),
    Color(0xFFD81B60),
    Color(0xFF7B1FA2),
    Color(0xFF5D4037),
    Color(0xFF263238),
    Color(0xFFDFE6F6),
  ];

  @override
  void initState() {
    super.initState();
    _color = Color(widget.initialColor);
    _hexController = TextEditingController(text: _toHex(_color));
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  String _toHex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _updateColor(Color c) {
    setState(() {
      _color = c;
      _hexController.text = _toHex(c);
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = (_color.r * 255.0).round();
    final g = (_color.g * 255.0).round();
    final b = (_color.b * 255.0).round();

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _color,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade400),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _hexController,
                    decoration: const InputDecoration(
                      labelText: 'Hex Color',
                      hintText: '#RRGGBB',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (val) {
                      final cleaned = val.replaceAll('#', '').trim();
                      if (cleaned.length == 6) {
                        final parsed = int.tryParse('FF$cleaned', radix: 16);
                        if (parsed != null) {
                          setState(() => _color = Color(parsed));
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _swatches.map((s) {
                final selected = s.toARGB32() == _color.toARGB32();
                return GestureDetector(
                  onTap: () => _updateColor(s),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: s,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.blueAccent : Colors.grey.shade400,
                        width: selected ? 3 : 1,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _slider('R', r.toDouble(), Colors.red,
                (v) => _updateColor(Color.fromARGB(255, v.round(), g, b))),
            _slider('G', g.toDouble(), Colors.green,
                (v) => _updateColor(Color.fromARGB(255, r, v.round(), b))),
            _slider('B', b.toDouble(), Colors.blue,
                (v) => _updateColor(Color.fromARGB(255, r, g, v.round()))),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CANCEL'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_color.toARGB32()),
          child: const Text('OK'),
        ),
      ],
    );
  }

  Widget _slider(
      String label, double value, Color active, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(
            width: 18,
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(
          child: Slider(
            value: value.clamp(0, 255),
            min: 0,
            max: 255,
            activeColor: active,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
            width: 30,
            child: Text('${value.round()}', textAlign: TextAlign.right)),
      ],
    );
  }
}
