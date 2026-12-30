import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../engine/calc_engine.dart';
import '../../models/app_settings.dart';
import '../../models/theme_presets.dart';

class ResultDetailDialog extends StatelessWidget {
  final int? lineNumber;
  final double value;
  final AppSettings settings;
  final CalcThemeColors theme;
  final VoidCallback? onInsertLineRef;

  const ResultDetailDialog({
    super.key,
    required this.lineNumber,
    required this.value,
    required this.settings,
    required this.theme,
    this.onInsertLineRef,
  });

  void _copy(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied "$text" to clipboard'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = settings.resultDialogConfig;
    final decimalStr = CalcEngine.formatNumber(value, settings);
    final hexStr = CalcEngine.formatHex(value);
    final binStr = CalcEngine.formatBinary(value);
    final octStr = CalcEngine.formatOctal(value);

    final taxFactor = 1.0 + (settings.taxRate / 100.0);
    final taxIncludedVal = value * taxFactor;
    final taxIncludedDiff = taxIncludedVal - value;

    final taxExcludedVal = taxFactor == 0 ? value : value / taxFactor;
    final plainExcluded = CalcEngine.formatNumber(
      taxExcludedVal,
      settings.copyWith(resultDisplayFormat: ResultDisplayFormat.plainDot),
      overrideDecimals: settings.taxDecimalPlaces,
      overrideRounding: settings.taxRoundingBehavior,
      overrideFixed: settings.taxDecimalPlaces > 0,
      includeCurrency: false,
    );
    final taxExcludedRounded =
        double.tryParse(plainExcluded) ?? taxExcludedVal;
    final taxExcludedDiff = value - taxExcludedRounded;

    final taxIncStr = CalcEngine.formatNumber(
      taxIncludedVal,
      settings,
      overrideDecimals: settings.taxDecimalPlaces,
      overrideRounding: settings.taxRoundingBehavior,
    );
    final taxIncDiffStr = CalcEngine.formatNumber(
      taxIncludedDiff,
      settings,
      overrideDecimals: settings.taxDecimalPlaces,
      overrideRounding: settings.taxRoundingBehavior,
    );
    final taxExcStr = CalcEngine.formatNumber(
      taxExcludedVal,
      settings,
      overrideDecimals: settings.taxDecimalPlaces,
      overrideRounding: settings.taxRoundingBehavior,
    );
    final taxExcDiffStr = CalcEngine.formatNumber(
      taxExcludedDiff,
      settings,
      overrideDecimals: settings.taxDecimalPlaces,
      overrideRounding: settings.taxRoundingBehavior,
    );

    final isDark = theme.isDark;
    final bgColor = isDark ? const Color(0xFF2D2E2A) : Colors.white;
    final labelColor = isDark ? Colors.white70 : Colors.grey.shade700;
    final valColor = isDark ? Colors.white : Colors.black87;

    Widget row(String label, String displayVal, String copyVal) {
      return InkWell(
        onTap: () => _copy(context, copyVal),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 118,
                child: Text(
                  '$label :',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: labelColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  displayVal,
                  style: TextStyle(
                    fontSize: 15.5,
                    color: valColor,
                  ),
                ),
              ),
              Icon(
                Icons.copy_rounded,
                size: 15,
                color: labelColor.withAlpha(150),
              ),
            ],
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: bgColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            if (lineNumber != null)
              OutlinedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onInsertLineRef?.call();
                },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: isDark ? Colors.white38 : Colors.grey.shade400,
                  ),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                ),
                child: Text(
                  'Line $lineNumber',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: valColor,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Total',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: valColor,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            if (cfg.showDecimal) row('Decimal', decimalStr, decimalStr),
            if (cfg.showHex) row('Hex', hexStr, '0x${hexStr.replaceAll(' ', '')}'),
            if (cfg.showBinary)
              row('Binary', binStr, '0b${binStr.replaceAll(' ', '')}'),
            if (cfg.showOctal) row('Octal', octStr, octStr),
            if (cfg.showTaxIncluded)
              row('Tax included', '$taxIncStr ($taxIncDiffStr)', taxIncStr),
            if (cfg.showTaxExcluded)
              row('Tax excluded', '$taxExcStr ($taxExcDiffStr)', taxExcStr),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _copy(context, decimalStr),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(
                    lineNumber != null ? 'Copy Result' : 'Copy Total',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              lineNumber != null
                  ? 'Tap any row to copy • Tap Line $lineNumber to insert reference'
                  : 'Tap any row to copy to clipboard',
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.white54 : Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      ),
    );
  }
}
