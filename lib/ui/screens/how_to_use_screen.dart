import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/note_templates.dart';
import '../../services/sound_haptic_service.dart';
import '../../state/app_controller.dart';

class HowToUseScreen extends StatelessWidget {
  final AppController controller;

  const HowToUseScreen({super.key, required this.controller});

  static const String supportPhone = '+91 9700836368';

  void _copySupportNumber(BuildContext context) {
    Clipboard.setData(const ClipboardData(text: supportPhone));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied support number $supportPhone'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Widget _buildContactBanner(
    BuildContext context, {
    required Key cardKey,
    required Color badgeBg,
    required Color badgeFg,
    required String heading,
    required String body,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      key: cardKey,
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      color: cs.surfaceContainerHighest.withAlpha(115),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Theme.of(context).dividerColor.withAlpha(90)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _copySupportNumber(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.support_agent, color: badgeFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      heading,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SelectableText(
                      supportPhone,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withAlpha(175),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy number',
                onPressed: () => _copySupportNumber(context),
                icon: Icon(
                  Icons.copy_rounded,
                  size: 20,
                  color: cs.onSurfaceVariant,
                ),
              ),
              IconButton(
                tooltip: 'WhatsApp Support',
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
    );
  }

  Widget _featureCard(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String stepNumber,
    required String title,
    required String summary,
    required List<String> bullets,
    String? example,
    Widget? footerAction,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Theme.of(context).dividerColor.withAlpha(80)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconColor.withAlpha(28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: iconColor, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stepNumber,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: iconColor,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              summary,
              style: TextStyle(
                fontSize: 13.2,
                color: cs.onSurface.withAlpha(215),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            for (final bullet in bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Icon(Icons.circle, size: 6, color: iconColor),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bullet,
                        style: TextStyle(
                          fontSize: 12.8,
                          color: cs.onSurface.withAlpha(205),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (example != null) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withAlpha(110),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  example,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.3,
                    height: 1.35,
                  ),
                ),
              ),
            ],
            if (footerAction != null) ...[
              const SizedBox(height: 8),
              footerAction,
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = controller.settings.activeTheme(
      MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    );
    final actionBg = Color(theme.actionBarBg);
    final actionFg = Color(theme.actionBarText);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: actionBg,
        foregroundColor: actionFg,
        title: const Text('How to Use Smart Calc'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _buildContactBanner(
              context,
              cardKey: const Key('how_to_use_contact_card'),
              badgeBg: actionBg,
              badgeFg: actionFg,
              heading: 'New Features, Help & Custom Requests',
              body:
                  'Want any new feature, improvement, or help using the app? Tap to copy or message on WhatsApp.',
            ),
            _featureCard(
              context,
              icon: Icons.edit_note_rounded,
              iconColor: const Color(0xFF007AFF),
              stepNumber: 'STEP 1 • SMART NOTEPAD',
              title: 'Type Notes & Numbers Together (Live Total)',
              summary:
                  'Write item names and prices naturally on each line. Smart Calc calculates every line on the right in real time and adds up the Grand Total in the top bar.',
              bullets: const [
                'Single-line item counter: shows how many item values were added so far right next to Smart Calc.',
                'Empty lines stay blank without breaking serial numbers.',
                'Tap any line result for Hex, Binary, Octal, Tax breakdown, or 1-tap Copy.',
                'Long-press or tap the Total bar anytime to copy the grand total.',
              ],
              example:
                  'Rice 5kg: 65 * 5          -> ₹325\nMilk & Bread: 60 + 45    -> ₹105\nGrand Total (top bar)    -> ₹430',
              footerAction: OutlinedButton.icon(
                key: const Key('how_to_use_try_sample_btn'),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Load Sample Grocery Sheet'),
                onPressed: () async {
                  await controller.applyTemplate(kBuiltInNoteTemplates.first);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Loaded sample Grocery Shopping sheet'),
                      ),
                    );
                  }
                },
              ),
            ),
            _featureCard(
              context,
              icon: Icons.percent_rounded,
              iconColor: const Color(0xFF1E8E3E),
              stepNumber: 'FEATURE 2 • TAX, DISCOUNTS & SUBTOTALS',
              title: 'Percentages, @ Intermediate Lines & Subtotals',
              summary:
                  'Calculate GST, discounts, markups, and multi-step bills accurately without double counting.',
              bullets: const [
                'Use + 18% (tax), - 20% (discount), or * 15% (share).',
                'Start any scratch or reference line with @ so it calculates live without adding into Subtotal or Grand Total.',
                'Type Subtotal to sum all non-@ lines above it.',
                'Use aggregates like sum(\$1, \$3), avg(10, 20, 30), median(...).',
              ],
              example:
                  '@ Item Total: 450 * 2 + 180\nPayable + 18% GST: \$1 + 18%   -> ₹1,274.4',
            ),
            _featureCard(
              context,
              icon: Icons.functions_rounded,
              iconColor: const Color(0xFF5856D6),
              stepNumber: 'FEATURE 3 • FORMULAS & EXTENSIONS',
              title: 'Variables, Line References & User Extensions',
              summary:
                  'Give values readable names or reuse earlier lines cleanly across long sheets.',
              bullets: const [
                'Assign variables: rate = 120, then use rate * 8 on later lines.',
                'Reference lines with \$1, \$2 (or switch to #1 in Settings); line numbers auto-update when you insert lines above.',
                'Create reusable constants, custom buttons, and JavaScript functions in Settings -> User extensions.',
              ],
              example: 'rate = 450\ndays = 6\nSalary: rate * days',
            ),
            _featureCard(
              context,
              icon: Icons.currency_rupee_rounded,
              iconColor: const Color(0xFFFF9500),
              stepNumber: 'FEATURE 4 • CURRENCY & CONVERTERS',
              title: 'Currency Switcher, Number Format & Unit Converter',
              summary:
                  'Defaults to Indian Rupee (₹) and Indian lakh/crore grouping (12,34,567.89), with instant switching.',
              bullets: const [
                'Tap the currency symbol badge at the top bar to switch to USD (\$), EUR (€), GBP (£), AED, or other world currencies.',
                'Convert units directly in a line: 100 km to m, 98.6 degF to degC, 5 kg to g.',
                'Convert currencies directly: 100 USD to INR (uses live cached rates).',
              ],
            ),
            _featureCard(
              context,
              icon: Icons.mic_rounded,
              iconColor: const Color(0xFFE53935),
              stepNumber: 'FEATURE 5 • VOICE TYPING & AUDIO NOTES',
              title: 'Speak Numbers in Any Language & Save Voice Clips',
              summary:
                  'Hands-free dictation converts spoken numbers and math words directly into digits & operators.',
              bullets: const [
                'Tap the Mic button in the keypad toolbar to speak in English, Telugu, Hindi, Tamil, or your chosen language.',
                'Spoken numbers and symbols ("into", "by", "plus", "minus", "comma") turn into 1, 2, *, /, +, - automatically.',
                'Tap Record Audio to save voice recordings together with your calculation sheet.',
              ],
            ),
            _featureCard(
              context,
              icon: Icons.dashboard_customize_outlined,
              iconColor: const Color(0xFF00897B),
              stepNumber: 'FEATURE 6 • READY-MADE TEMPLATES',
              title: 'Start Fast with Built-in Sheet Templates',
              summary:
                  'Open Left Menu -> Templates to load structured calculators in one tap.',
              bullets: const [
                'Includes Grocery List, 18% GST Shop Bill, Monthly Budget, Trip Expense Split, and Unit & Currency sheets.',
                'Any existing unsaved note is automatically backed up to Drafts before loading a template.',
              ],
            ),
            _featureCard(
              context,
              icon: Icons.dialpad_rounded,
              iconColor: const Color(0xFF636366),
              stepNumber: 'FEATURE 7 • KEYPADS, UNDO/REDO & BOLD MODE',
              title: 'Custom Keypads, Top Undo/Redo & Bold Text',
              summary:
                  'Designed for fast one-handed thumb entry on phones and tablets.',
              bullets: const [
                'Undo and Redo sit cleanly in the top app bar so keypad rows stay large and easy to tap.',
                'Delete and Enter keys are on the top keypad row; Left/Right cursor arrow keys sit on the bottom row.',
                'Switch between 123 math keypad, ABC text keypad, Converter strip, and B (Bold) toggle anytime.',
                'Customize or add extra keypad pages in Settings -> Keypad Settings -> Customize Keypad.',
              ],
            ),
            _featureCard(
              context,
              icon: Icons.folder_copy_rounded,
              iconColor: const Color(0xFFFF9500),
              stepNumber: 'FEATURE 8 • FILES, FOLDERS & HISTORY',
              title: 'Folders, Combined Folder Total, Duplicate & Trash',
              summary:
                  'Keep every customer bill, shop account, and monthly list organized and searchable.',
              bullets: const [
                'Create folders and subfolders; see the Combined Folder Total banner showing the sum of all sheets inside.',
                'Search across filenames, contents, and totals from the top search bar.',
                'Pin urgent notes to the top, Duplicate recurring bills in 1 tap, restore Version History snapshots, or recover deleted notes from Trash.',
              ],
            ),
            _featureCard(
              context,
              icon: Icons.chat_rounded,
              iconColor: const Color(0xFF25D366),
              stepNumber: 'FEATURE 9 • WHATSAPP, PNG & PDF EXPORT',
              title: 'Share Clean Bills as PNG Image, PDF or Text',
              summary:
                  'Share polished receipts directly to WhatsApp or other apps.',
              bullets: const [
                'Tapping Share to WhatsApp sends a crisp PNG image by default (configurable in Settings -> Editor Settings -> Default WhatsApp share to Image, PDF, or Ask Every Time).',
                'PDF exports place the Grand Total right below the items table with optional business header & timestamp.',
                'Audio-only voice notes automatically share along with text when sent via WhatsApp.',
              ],
            ),
            _featureCard(
              context,
              icon: Icons.cloud_done_rounded,
              iconColor: const Color(0xFF0A84FF),
              stepNumber: 'FEATURE 10 • GOOGLE DRIVE BACKUP',
              title: 'Automatic Mirrored Folders & Reinstall Restore',
              summary:
                  'Never lose your calculations when changing phones or reinstalling.',
              bullets: const [
                'Connect Google Drive once from the Left Menu or Settings -> Google Drive Backup & Restore.',
                'Your folders, saved sheets, drafts, voice recordings, and custom settings mirror automatically into "Smart Calc Backup" on your Drive.',
                'Restore your entire library with one tap after reinstalling.',
              ],
            ),
            _featureCard(
              context,
              icon: Icons.picture_in_picture_alt_rounded,
              iconColor: const Color(0xFFAF52DE),
              stepNumber: 'FEATURE 11 • FLOATING WIDGET, LOCK & THEMES',
              title: 'Floating Calculator, App Lock & Custom Themes',
              summary:
                  'Power tools for multitasking, privacy, and comfortable viewing.',
              bullets: const [
                'Turn on Floating Widget from the Left Menu to calculate on top of WhatsApp, Chrome, or billing apps.',
                'Enable Passcode / Fingerprint Lock in Settings -> Passcode Security.',
                'Switch between Light/Dark mode from the Left Menu header or customize every color in Appearance Settings.',
              ],
            ),
            _buildContactBanner(
              context,
              cardKey: const Key('how_to_use_bottom_contact_card'),
              badgeBg: const Color(0xFF25D366),
              badgeFg: Colors.white,
              heading: 'Need Anything New Added?',
              body:
                  'If you want any new feature, custom template, or support, contact $supportPhone.',
            ),
          ],
        ),
      ),
    );
  }
}
