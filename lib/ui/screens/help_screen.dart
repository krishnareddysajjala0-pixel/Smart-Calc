import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/sound_haptic_service.dart';
import '../../state/app_controller.dart';

class HelpScreen extends StatelessWidget {
  final AppController controller;

  const HelpScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final theme = controller.settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    Widget section(String title, List<String> lines) {
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.readableAccent)),
              const SizedBox(height: 8),
              ...lines.map((l) => Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(l, style: const TextStyle(fontSize: 13.5)),
                  )),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Smart Calc Help & Grammar'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              key: const Key('help_contact_card'),
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 0,
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withAlpha(110),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: Theme.of(context).dividerColor.withAlpha(90),
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  Clipboard.setData(
                    const ClipboardData(text: '+91 9700836368'),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Copied support number +91 9700836368'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Color(theme.actionBarBg),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.support_agent,
                          color: Color(theme.actionBarText),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Support & Contact',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            SelectableText(
                              '+91 9700836368',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tap card to copy or message on WhatsApp',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withAlpha(165),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy number',
                        onPressed: () {
                          Clipboard.setData(
                            const ClipboardData(text: '+91 9700836368'),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content:
                                  Text('Copied support number +91 9700836368'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        icon: Icon(
                          Icons.copy_rounded,
                          size: 20,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Chat on WhatsApp',
                        onPressed: () => SoundHapticService.openExternalUrl(
                          'https://wa.me/919700836368',
                        ),
                        icon: const Icon(
                          Icons.chat_rounded,
                          size: 20,
                          color: Color(0xFF25D366),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          section('Basic Calculations & Mixed Text', [
            '• Write math and words naturally on any line:',
            '  \$4.99 * 10packs + \$5.9(shipping)  →  55.8',
            '  298 JPY * 5 pcs  →  1,490',
            '• Implicit multiplication: (2 + 3)4 = 20, π5 ^ 2 = 78.54',
            '• Scientific notation: 1.5E-10, 1.5E+10',
          ]),
          section('Comments & Intermediate Lines', [
            '• // everything after // is ignored',
            '• : everything to the LEFT of : is ignored',
            '  Salary for 10/2026: 950 * 120  →  114,000',
            '• ; everything to the RIGHT of ; is ignored',
            '• @ at start of line calculates without adding to Total:',
            '  @ 2500 * 12  →  30,000',
          ]),
          section('Percentages (%)', [
            '• 1000 + 8%  →  1,080',
            '• 2500 - 20%  →  2,000',
            '• 1000 + (8% + 2%)  →  1,100',
            '• 1000 * 15%  →  150',
            '• 1000 / 10%  →  10,000',
          ]),
          section('Variables, Line References & Subtotals', [
            '• Tap any line number in the left gutter to insert \$N (or #N).',
            '• Line references update automatically when lines shift.',
            '• Assign variables: taxRate = 0.18',
            '• Write Subtotal on a line to sum since the previous Subtotal.',
          ]),
          section('Hex, Octal, Binary & Bitwise', [
            '• Prefixes: 0xFF (hex), 0o77 (octal), 0b1010 (binary)',
            '• Bitwise: &, and, |, or, ~, not, XOR, <<, >>',
            '• Combinatorics: 5! = 120, 5P2 = 20, 5C2 = 10',
          ]),
          section('Functions, Units & Currencies', [
            '• Trig (Deg/Rad/Grad): sin, asin, sinh, cos, acos, cosh, tan, atan, tanh',
            '• Logs & Roots: log, log2, ln, exp, √, cbrt, abs',
            '• Rounding: round, rhup(x, p), ceil, rup(x, p), floor, rdown(x, p)',
            '• Aggregates: sum(\$1, \$6), avg, max, min, var, stdev, median',
            '• Financial: pmt, ipmt, ppmt, fv, pv, nper, rate',
            '• Unit Conversion: 5 miles to km, 100 degF to degC, 2 cups to ml',
            '• Currency Conversion: \$100 to EUR, 100 USD to INR, 0.5 BTC to USD',
          ]),
        ],
      ),
      ),
    );
  }
}
