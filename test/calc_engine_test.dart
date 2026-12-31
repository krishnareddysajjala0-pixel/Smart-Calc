import 'package:flutter_test/flutter_test.dart';
import 'package:krishcalc/engine/calc_engine.dart';
import 'package:krishcalc/engine/currency_converter.dart';
import 'package:krishcalc/models/app_settings.dart';
import 'package:krishcalc/models/note_models.dart';
import 'package:krishcalc/models/note_templates.dart';

void main() {
  late CalcEngine engine;
  const settings = AppSettings();

  setUp(() {
    engine = CalcEngine(CurrencyConverterEngine());
  });

  test('Play Store shopping comparison example', () {
    const sheet = '''
Amazon
\$4.99 * 10packs

eBay
\$4.29 * 10packs + \$5.9(shipping)

Alibaba
\$4.1 * 10packs + \$8(shipping)
''';
    final res = engine.evaluateSheet(text: sheet, settings: settings);
    expect(res.lines[0].hasNumericResult, false);
    expect(res.lines[1].value, closeTo(49.9, 1e-6));
    expect(res.lines[3].hasNumericResult, false);
    expect(res.lines[4].value, closeTo(48.8, 1e-6));
    expect(res.lines[7].value, closeTo(49.0, 1e-6));
    expect(res.total, closeTo(147.7, 1e-6));
  });

  test('Play Store About this app multi-item & tax examples', () {
    const sheet = '''
USD 18 * 2 items + USD 4 (shipping)
USD 19 * 2 items (free shipping) + 8% (sales tax)
USD 18.30 * 2 items + USD 5 (shipping) - USD 2 (point redemption)
''';
    final res = engine.evaluateSheet(text: sheet, settings: settings);
    expect(res.lines[0].value, closeTo(40.0, 1e-6));
    expect(res.lines[1].value, closeTo(41.04, 1e-6));
    expect(res.lines[2].value, closeTo(39.6, 1e-6));
  });

  test('All CalcNote percentage grammar rules', () {
    const sheet = '''
1000 + 8%
2500 - 20%
1000 + (8% + 2%)
1000 + (20% - 5%)
1000 * 15%
1000 / 10%
1000 + 10% + 10%
1000 + 10% * 10
''';
    final res = engine.evaluateSheet(text: sheet, settings: settings);
    expect(res.lines[0].value, closeTo(1080, 1e-6));
    expect(res.lines[1].value, closeTo(2000, 1e-6));
    expect(res.lines[2].value, closeTo(1100, 1e-6));
    expect(res.lines[3].value, closeTo(1150, 1e-6));
    expect(res.lines[4].value, closeTo(150, 1e-6));
    expect(res.lines[5].value, closeTo(10000, 1e-6));
    expect(res.lines[6].value, closeTo(1210, 1e-6));
    expect(res.lines[7].value, closeTo(1001, 1e-6));
  });

  test('Hex, Octal, Binary, Bitwise, Combinatorics & Implicit Multiplication', () {
    const sheet = '''
0xFF + 0x01
0o77 + 0o01
0b01011101 + 0b00000001
0b01011100 & 0xF0
(2 + 3)4
5!
5P2
5C2
√2 ^ 2
1.5E+10
''';
    final res = engine.evaluateSheet(text: sheet, settings: settings);
    expect(res.lines[0].value, 256);
    expect(res.lines[1].value, 64);
    expect(res.lines[2].value, 94);
    expect(res.lines[3].value, 80);
    expect(res.lines[4].value, 20);
    expect(res.lines[5].value, 120);
    expect(res.lines[6].value, 20);
    expect(res.lines[7].value, 10);
    expect(res.lines[8].value, closeTo(2.0, 1e-6));
    expect(res.lines[9].value, 15000000000.0);
  });

  test('Comments (: ; //), @ intermediate, Subtotal, Variables, Line refs', () {
    const sheet = '''
Salary for 10/2016: 950 JPY * 120 hours
950 JPY * 120 hours; Bonus note
@ 2500 * 12
MonthlySalary = 1200 JPY * 140 hours
Subtotal
\$1 + \$4
''';
    final res = engine.evaluateSheet(text: sheet, settings: settings);
    expect(res.lines[0].value, 114000);
    expect(res.lines[1].value, 114000);
    expect(res.lines[2].value, 30000);
    expect(res.lines[2].isIntermediate, true);
    expect(res.lines[3].value, 168000);
    // Subtotal excludes @ intermediate line (30000): 114000 + 114000 + 168000 = 396000
    expect(res.lines[4].value, 396000);
    expect(res.lines[4].isSubtotal, true);
    // $1 + $4 = 114000 + 168000 = 282000
    expect(res.lines[5].value, 282000);
    // Total = 396000 + 282000 = 678000 (Subtotal not double counted, @ not counted)
    expect(res.total, 678000);
  });

  test('Trig (Degrees), Rounding, Aggregates & Financial functions', () {
    final degSettings = settings.copyWith(angleUnit: AngleUnit.degrees);
    const sheet = '''
sin(30)
asin(sin(30))
rhup(153.47, 1)
rup(153.47, -1)
rdown(153.47, 1)
sum(\$1, \$3)
avg(10, 20, 30)
median(10, 50, 20, 40)
''';
    final res = engine.evaluateSheet(text: sheet, settings: degSettings);
    expect(res.lines[0].value, closeTo(0.5, 1e-9));
    expect(res.lines[1].value, closeTo(30.0, 1e-9));
    expect(res.lines[2].value, closeTo(153.5, 1e-9));
    expect(res.lines[3].value, closeTo(160.0, 1e-9));
    expect(res.lines[4].value, closeTo(153.4, 1e-9));
    expect(res.lines[5].value, closeTo(184.0, 1e-9));
    expect(res.lines[6].value, closeTo(20.0, 1e-9));
    expect(res.lines[7].value, closeTo(30.0, 1e-9));
  });

  test('Unit and Currency Conversions', () {
    const sheet = '''
100 km to m
32 degF to degC
100 USD to USD
''';
    final res = engine.evaluateSheet(text: sheet, settings: settings);
    expect(res.lines[0].value, closeTo(100000, 1e-6));
    expect(res.lines[1].value, closeTo(0, 1e-6));
    expect(res.lines[2].value, closeTo(100, 1e-6));
  });

  test('User-defined JS function (BMI & vals)', () {
    const bmiFn = UserFunction(
      id: 'f1',
      name: 'bmi',
      parameters: [
        UserFunctionParam(name: 'height'),
        UserFunctionParam(name: 'weight'),
      ],
      bodyCode:
          'var h = val(height) / 100;\nvar w = val(weight);\nreturn w / (h * h);',
    );
    const prodFn = UserFunction(
      id: 'f2',
      name: 'product',
      parameters: [
        UserFunctionParam(name: 'p1'),
        UserFunctionParam(name: 'p2'),
      ],
      bodyCode: '''
var values;
if (isRef(p1) && isRef(p2)) {
  values = vals(p1, p2);
} else {
  values = [val(p1), val(p2)];
}
var total = 1;
values.forEach(function(value) {
  total *= parseInt(value);
});
return total;
''',
    );
    const sheet = '''
2
3
4
bmi(178, 70)
product(\$1, \$3)
''';
    final res = engine.evaluateSheet(
      text: sheet,
      settings: settings,
      userFunctions: const [bmiFn, prodFn],
    );
    expect(res.lines[3].value, closeTo(22.0931701, 1e-5));
    expect(res.lines[4].value, closeTo(24.0, 1e-6));
  });

  test('Line reference remapping on line insert', () {
    const oldText = '100\n200\n\$1 + \$2';
    const newText = '50\n100\n200\n\$1 + \$2';
    final remapped = CalcEngine.remapLineReferences(oldText, newText, '\$');
    expect(remapped, '50\n100\n200\n\$2 + \$3');
  });

  test('Built-in templates evaluate cleanly without errors', () {
    for (final t in kBuiltInNoteTemplates) {
      final res = engine.evaluateSheet(text: t.content, settings: settings);
      expect(res.total.isNaN, isFalse, reason: 'Template ${t.id} NaN');
      expect(res.total.isInfinite, isFalse, reason: 'Template ${t.id} Inf');
    }
    final grocery = engine.evaluateSheet(
      text: kBuiltInNoteTemplates.firstWhere((t) => t.id == 'grocery').content,
      settings: settings,
    );
    expect(grocery.total, closeTo(1031.0, 1e-6));
    expect(grocery.formattedTotal, '₹1,031');

    final gst = engine.evaluateSheet(
      text: kBuiltInNoteTemplates.firstWhere((t) => t.id == 'gst_bill').content,
      settings: settings,
    );
    expect(gst.total, closeTo(2006.0, 1e-6));
    expect(gst.formattedTotal, '₹2,006');
  });
}
