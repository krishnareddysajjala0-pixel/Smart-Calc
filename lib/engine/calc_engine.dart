import 'dart:math' as math;
import 'package:decimal/decimal.dart';
import '../models/app_settings.dart';
import '../models/note_models.dart';
import 'currency_converter.dart';
import 'js_interpreter.dart';
import 'unit_converter.dart';

enum SyntaxTokenKind {
  normal,
  wordOrComment,
  operatorOrSymbol,
  variableOrRef,
  keyword,
}

class SyntaxSpanToken {
  final int start;
  final int end;
  final SyntaxTokenKind kind;

  const SyntaxSpanToken(this.start, this.end, this.kind);
}

class LineEvalResult {
  final int lineNumber; // 1-based
  final String rawLine;
  final double? value;
  final Decimal? highPrecValue;
  final bool isIntermediate; // @ prefix
  final bool isSubtotal;
  final bool isTotalKeyword;
  final bool hasError;
  final String formattedResult;

  const LineEvalResult({
    required this.lineNumber,
    required this.rawLine,
    this.value,
    this.highPrecValue,
    this.isIntermediate = false,
    this.isSubtotal = false,
    this.isTotalKeyword = false,
    this.hasError = false,
    this.formattedResult = '',
  });

  bool get hasNumericResult => value != null && !value!.isNaN && !value!.isInfinite;
}

class SheetEvalResult {
  final List<LineEvalResult> lines;
  final double total;
  final Decimal highPrecTotal;
  final String formattedTotal;
  final Map<String, double> variables;

  const SheetEvalResult({
    required this.lines,
    required this.total,
    required this.highPrecTotal,
    required this.formattedTotal,
    required this.variables,
  });
}

class _EvalVal {
  final double numVal;
  final Decimal? decVal;
  final bool isPercent;
  final int? lineRefNumber;
  final String? overrideCurrencySymbol;

  const _EvalVal(
    this.numVal, {
    this.decVal,
    this.isPercent = false,
    this.lineRefNumber,
    this.overrideCurrencySymbol,
  });

  Decimal get asDecimal =>
      decVal ?? Decimal.tryParse(numVal.toString()) ?? Decimal.zero;
}

class _Tok {
  final String kind; // num, hex, oct, bin, id, ref, sym, pct
  final String text;
  final int offset;
  final double? numVal;
  final Decimal? decVal;
  final int? refLine;

  const _Tok(
    this.kind,
    this.text,
    this.offset, {
    this.numVal,
    this.decVal,
    this.refLine,
  });
}

class CalcEngine {
  final CurrencyConverterEngine currencyEngine;

  CalcEngine(this.currencyEngine);

  static const Set<String> _reservedIds = {
    'mod',
    'xor',
    'and',
    'or',
    'not',
    'to',
    'in',
    'p',
    'c',
  };

  static const Set<String> _builtinFunctions = {
    'sin',
    'asin',
    'sinh',
    'cos',
    'acos',
    'cosh',
    'tan',
    'atan',
    'tanh',
    'log',
    'log10',
    'log2',
    'ln',
    'exp',
    'round',
    'rhup',
    'ceil',
    'rup',
    'floor',
    'rdown',
    'sqrt',
    'cbrt',
    'abs',
    'pow',
    'sum',
    'avg',
    'max',
    'min',
    'var',
    'stdev',
    'median',
    'pmt',
    'ipmt',
    'ppmt',
    'fv',
    'pv',
    'nper',
    'rate',
  };

  static final Map<String, String> functionSignatures = {
    'sin': 'sin(x)',
    'asin': 'asin(x)',
    'sinh': 'sinh(x)',
    'cos': 'cos(x)',
    'acos': 'acos(x)',
    'cosh': 'cosh(x)',
    'tan': 'tan(x)',
    'atan': 'atan(x)',
    'tanh': 'tanh(x)',
    'log': 'log(x)',
    'log2': 'log2(x)',
    'ln': 'ln(x)',
    'exp': 'exp(x)',
    'round': 'round(x)',
    'rhup': 'rhup(x, places)',
    'ceil': 'ceil(x)',
    'rup': 'rup(x, places)',
    'floor': 'floor(x)',
    'rdown': 'rdown(x, places)',
    'cbrt': 'cbrt(x)',
    'abs': 'abs(x)',
    'sum': 'sum(val1, val2)',
    'avg': 'avg(val1, val2)',
    'max': 'max(val1, val2)',
    'min': 'min(val1, val2)',
    'var': 'var(val1, val2)',
    'stdev': 'stdev(val1, val2)',
    'median': 'median(val1, val2)',
    'pmt': 'pmt(rate, nper, pv, [fv], [type])',
    'ipmt': 'ipmt(rate, per, nper, pv, [fv], [type])',
    'ppmt': 'ppmt(rate, per, nper, pv, [fv], [type])',
    'fv': 'fv(rate, nper, pmt, [pv], [type])',
    'pv': 'pv(rate, nper, pmt, [fv], [type])',
    'nper': 'nper(rate, pmt, pv, [fv], [type])',
    'rate': 'rate(nper, pmt, pv, [fv], [type], [guess])',
  };

  static final Map<String, String> functionHelpDescriptions = {
    'sin': 'Returns the trigonometric sine of an angle.',
    'asin': 'Returns the arc sine of a value (-pi/2 to pi/2).',
    'sinh': 'Returns the hyperbolic sine of a value.',
    'cos': 'Returns the trigonometric cosine of an angle.',
    'acos': 'Returns the arc cosine of a value (0 to pi).',
    'cosh': 'Returns the hyperbolic cosine of a value.',
    'tan': 'Returns the trigonometric tangent of an angle.',
    'atan': 'Returns the arc tangent of a value (-pi/2 to pi/2).',
    'tanh': 'Returns the hyperbolic tangent of a value.',
    'log': 'Returns the base 10 logarithm of a value.',
    'log2': 'Returns the base 2 logarithm of a value.',
    'ln': 'Returns the natural logarithm (base e) of a value.',
    'exp': 'Returns Euler\'s number e raised to the power x.',
    'round': 'Rounds to closest integer with ties rounding up.',
    'rhup': 'Rounds x to specified decimal places (standard half-up). Places may be negative.',
    'ceil': 'Smallest integer >= x.',
    'rup': 'Rounds x up to specified decimal places.',
    'floor': 'Largest integer <= x.',
    'rdown': 'Rounds x down to specified decimal places.',
    'cbrt': 'Returns the cube root of x.',
    'abs': 'Returns the absolute value of x.',
    'sum': 'Sum of numbers or line reference range sum(\$1, \$6).',
    'avg': 'Average of numbers or line reference range avg(\$1, \$6).',
    'max': 'Maximum of numbers or line reference range max(\$1, \$6).',
    'min': 'Minimum of numbers or line reference range min(\$1, \$6).',
    'var': 'Variance of numbers or line reference range var(\$1, \$6).',
    'stdev': 'Standard deviation of numbers or line reference range stdev(\$1, \$6).',
    'median': 'Median of numbers or line reference range median(\$1, \$6).',
    'pmt': 'Calculates loan payment: rate, nper, pv, [fv], [type].',
    'ipmt': 'Interest payment for period per: rate, per, nper, pv, [fv], [type].',
    'ppmt': 'Principal payment for period per: rate, per, nper, pv, [fv], [type].',
    'fv': 'Future value of an investment: rate, nper, pmt, [pv], [type].',
    'pv': 'Present value of loan/investment: rate, nper, pmt, [fv], [type].',
    'nper': 'Number of periods: rate, pmt, pv, [fv], [type].',
    'rate': 'Interest rate per period: nper, pmt, pv, [fv], [type], [guess].',
  };

  SheetEvalResult evaluateSheet({
    required String text,
    required AppSettings settings,
    List<UserConstant> userConstants = const [],
    List<UserFunction> userFunctions = const [],
  }) {
    final rawLines = text.split('\n');
    final lineResults = <LineEvalResult>[];
    final lineValues = <double?>[];
    final lineDecValues = <Decimal?>[];
    final variables = <String, _EvalVal>{};

    final userConstMap = <String, double>{
      for (final c in userConstants) c.name.toLowerCase(): c.value,
    };
    final userFnMap = <String, UserFunction>{
      for (final f in userFunctions) f.name.toLowerCase(): f,
    };

    double subtotalAccum = 0.0;
    Decimal subtotalDecAccum = Decimal.zero;
    double totalAccum = 0.0;
    Decimal totalDecAccum = Decimal.zero;

    final subtotalKw = settings.subtotalKeyword.trim().isEmpty
        ? 'subtotal'
        : settings.subtotalKeyword.trim().toLowerCase();

    for (int i = 0; i < rawLines.length; i++) {
      final lineNo = i + 1;
      final raw = rawLines[i];
      final stripped = _stripComments(raw);
      final trimmed = stripped.trim();

      if (trimmed.isEmpty) {
        lineValues.add(null);
        lineDecValues.add(null);
        lineResults.add(LineEvalResult(lineNumber: lineNo, rawLine: raw));
        continue;
      }

      if (trimmed.toLowerCase() == subtotalKw) {
        final formatted = formatNumber(subtotalAccum, settings,
            dec: settings.highPrecision ? subtotalDecAccum : null);
        lineValues.add(subtotalAccum);
        lineDecValues.add(subtotalDecAccum);
        lineResults.add(LineEvalResult(
          lineNumber: lineNo,
          rawLine: raw,
          value: subtotalAccum,
          highPrecValue: subtotalDecAccum,
          isSubtotal: true,
          formattedResult: formatted,
        ));
        subtotalAccum = 0.0;
        subtotalDecAccum = Decimal.zero;
        continue;
      }

      if (trimmed.toLowerCase() == 'total') {
        final formatted = formatNumber(totalAccum, settings,
            dec: settings.highPrecision ? totalDecAccum : null);
        lineValues.add(totalAccum);
        lineDecValues.add(totalDecAccum);
        lineResults.add(LineEvalResult(
          lineNumber: lineNo,
          rawLine: raw,
          value: totalAccum,
          highPrecValue: totalDecAccum,
          isTotalKeyword: true,
          formattedResult: formatted,
        ));
        continue;
      }

      bool isIntermediate = false;
      String exprBody = trimmed;
      if (exprBody.startsWith('@')) {
        isIntermediate = true;
        exprBody = exprBody.substring(1).trim();
      }

      if (exprBody.isEmpty) {
        lineValues.add(null);
        lineDecValues.add(null);
        lineResults.add(LineEvalResult(
          lineNumber: lineNo,
          rawLine: raw,
          isIntermediate: isIntermediate,
        ));
        continue;
      }

      // Check variable assignment: `name = expr`
      String? assignVar;
      final eqIdx = _findAssignmentEquals(exprBody);
      if (eqIdx != -1) {
        final lhs = exprBody.substring(0, eqIdx).trim();
        if (_isValidVariableName(lhs)) {
          assignVar = lhs;
          exprBody = exprBody.substring(eqIdx + 1).trim();
        }
      }

      final evalVal = _evaluateExpression(
        exprBody: exprBody,
        currentLineNo: lineNo,
        lineValues: lineValues,
        lineDecValues: lineDecValues,
        variables: variables,
        settings: settings,
        userConstMap: userConstMap,
        userFnMap: userFnMap,
      );

      if (evalVal == null || evalVal.numVal.isNaN || evalVal.numVal.isInfinite) {
        lineValues.add(null);
        lineDecValues.add(null);
        lineResults.add(LineEvalResult(
          lineNumber: lineNo,
          rawLine: raw,
          isIntermediate: isIntermediate,
          hasError: _looksLikeBrokenMath(exprBody),
        ));
        continue;
      }

      if (assignVar != null) {
        variables[assignVar] = evalVal;
      }

      if (!isIntermediate) {
        subtotalAccum += evalVal.numVal;
        totalAccum += evalVal.numVal;
        if (settings.highPrecision) {
          subtotalDecAccum += evalVal.asDecimal;
          totalDecAccum += evalVal.asDecimal;
        }
      }

      final formatted = formatNumber(
        evalVal.numVal,
        settings,
        dec: settings.highPrecision ? evalVal.decVal : null,
        overrideCurrencySymbol: evalVal.overrideCurrencySymbol,
      );

      lineValues.add(evalVal.numVal);
      lineDecValues.add(evalVal.decVal);
      lineResults.add(LineEvalResult(
        lineNumber: lineNo,
        rawLine: raw,
        value: evalVal.numVal,
        highPrecValue: evalVal.decVal,
        isIntermediate: isIntermediate,
        formattedResult: formatted,
      ));
    }

    return SheetEvalResult(
      lines: lineResults,
      total: totalAccum,
      highPrecTotal: totalDecAccum,
      formattedTotal: formatNumber(
        totalAccum,
        settings,
        dec: settings.highPrecision ? totalDecAccum : null,
      ),
      variables: {for (final e in variables.entries) e.key: e.value.numVal},
    );
  }

  /// Counts how many item values / numeric operands have been entered on [rawLine].
  int countLineItemValues(
    String rawLine, {
    required AppSettings settings,
    Map<String, double> variables = const {},
    List<UserConstant> userConstants = const [],
    List<UserFunction> userFunctions = const [],
  }) {
    var exprBody = _stripComments(rawLine).trim();
    if (exprBody.isEmpty) return 0;

    final subtotalKw = settings.subtotalKeyword.trim().isEmpty
        ? 'subtotal'
        : settings.subtotalKeyword.trim().toLowerCase();
    final lower = exprBody.toLowerCase();
    if (lower == subtotalKw || lower == 'total') return 0;

    if (exprBody.startsWith('@')) {
      exprBody = exprBody.substring(1).trim();
      if (exprBody.isEmpty) return 0;
    }

    final eqIdx = _findAssignmentEquals(exprBody);
    if (eqIdx != -1) {
      final lhs = exprBody.substring(0, eqIdx).trim();
      if (_isValidVariableName(lhs)) {
        exprBody = exprBody.substring(eqIdx + 1).trim();
        if (exprBody.isEmpty) return 0;
      }
    }

    final varMap = <String, _EvalVal>{
      for (final e in variables.entries) e.key: _EvalVal(e.value),
    };
    final constMap = <String, double>{
      for (final c in userConstants) c.name.toLowerCase(): c.value,
    };
    final fnMap = <String, UserFunction>{
      for (final f in userFunctions) f.name.toLowerCase(): f,
    };

    // Merge formatted thousands commas (e.g. "1,250") outside function parens.
    final normalizedExpr = _collapseTopLevelThousandsCommas(exprBody);

    final tokens = _tokenizeMath(
      normalizedExpr,
      currentLineNo: 1,
      lineValues: const [],
      variables: varMap,
      settings: settings,
      userConstMap: constMap,
      userFnMap: fnMap,
    );

    int count = 0;
    for (final tok in tokens) {
      if (tok.kind == 'num' ||
          tok.kind == 'hex' ||
          tok.kind == 'oct' ||
          tok.kind == 'bin' ||
          tok.kind == 'ref') {
        count++;
      } else if (tok.kind == 'id') {
        final idLower = tok.text.toLowerCase();
        if (variables.containsKey(tok.text) ||
            constMap.containsKey(idLower) ||
            idLower == 'pi' ||
            idLower == 'e') {
          count++;
        }
      }
    }
    return count;
  }

  String _collapseTopLevelThousandsCommas(String input) {
    final sb = StringBuffer();
    int depth = 0;
    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      if (ch == '(') depth++;
      if (ch == ')' && depth > 0) depth--;
      if (depth == 0 &&
          ch == ',' &&
          i > 0 &&
          i + 3 < input.length &&
          RegExp(r'\d').hasMatch(input[i - 1]) &&
          RegExp(r'^\d{3}(?!\d)').hasMatch(input.substring(i + 1))) {
        continue;
      }
      sb.write(ch);
    }
    return sb.toString();
  }

  /// Strips `//` comments, `;` suffix comments, and `<memo>:` prefix comments.
  String _stripComments(String line) {
    String s = line;
    final hasAtPrefix = s.trimLeft().startsWith('@');
    final slashIdx = s.indexOf('//');
    if (slashIdx != -1) {
      s = s.substring(0, slashIdx);
    }
    final semiIdx = s.indexOf(';');
    if (semiIdx != -1) {
      s = s.substring(0, semiIdx);
    }
    final colonIdx = s.indexOf(':');
    if (colonIdx != -1) {
      s = s.substring(colonIdx + 1);
      if (hasAtPrefix && !s.trimLeft().startsWith('@')) {
        s = '@ $s';
      }
    }
    return s;
  }

  int _findAssignmentEquals(String expr) {
    int depth = 0;
    for (int i = 0; i < expr.length; i++) {
      final ch = expr[i];
      if (ch == '(') depth++;
      if (ch == ')' && depth > 0) depth--;
      if (ch == '=' && depth == 0) {
        final prev = i > 0 ? expr[i - 1] : '';
        final next = i + 1 < expr.length ? expr[i + 1] : '';
        if (prev != '=' && prev != '!' && prev != '<' && prev != '>' && next != '=') {
          return i;
        }
      }
    }
    return -1;
  }

  bool _isValidVariableName(String s) {
    if (s.isEmpty) return false;
    if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(s)) return false;
    final lower = s.toLowerCase();
    if (_reservedIds.contains(lower) || _builtinFunctions.contains(lower)) {
      return false;
    }
    return true;
  }

  bool _looksLikeBrokenMath(String s) {
    return RegExp(r'[+\-*/^=]').hasMatch(s) && RegExp(r'[0-9]').hasMatch(s);
  }

  _EvalVal? _evaluateExpression({
    required String exprBody,
    required int currentLineNo,
    required List<double?> lineValues,
    required List<Decimal?> lineDecValues,
    required Map<String, _EvalVal> variables,
    required AppSettings settings,
    required Map<String, double> userConstMap,
    required Map<String, UserFunction> userFnMap,
  }) {
    // Check for `<expr> <fromUnitOrCurrency> to|in <toUnitOrCurrency>`
    final convMatch = RegExp(
      r'^(.*?)\s+([a-zA-Z°µ²³/\-\$€£¥₹₩₽฿₫₪₱₺₴₦₿]+)\s+(?:to|in)\s+([a-zA-Z°µ²³/\-\$€£¥₹₩₽฿₫₪₱₺₴₦₿0-9()]+)\s*$',
      caseSensitive: false,
    ).firstMatch(exprBody);
    if (convMatch != null) {
      final lhsExpr = convMatch.group(1)!.trim();
      final fromTok = convMatch.group(2)!.trim();
      final toTok = convMatch.group(3)!.trim();

      // Handle `$100 to EUR` where `$` was attached to lhs number
      final lhsVal = _evaluatePureMath(
        exprBody: lhsExpr,
        currentLineNo: currentLineNo,
        lineValues: lineValues,
        lineDecValues: lineDecValues,
        variables: variables,
        settings: settings,
        userConstMap: userConstMap,
        userFnMap: userFnMap,
        forceDollarAsCurrency: true,
      );
      if (lhsVal != null) {
        final unitRes = UnitConverterEngine.convert(lhsVal.numVal, fromTok, toTok);
        if (unitRes != null) {
          return _EvalVal(unitRes, overrideCurrencySymbol: '');
        }
        if (settings.useCurrencyConverter) {
          final currRes = currencyEngine.convert(lhsVal.numVal, fromTok, toTok);
          if (currRes != null) {
            final toCode = currencyEngine.resolveCode(toTok);
            return _EvalVal(
              currRes,
              overrideCurrencySymbol: toCode != null
                  ? CurrencyConverterEngine.symbolForCode(toCode)
                  : '',
            );
          }
        }
      }
    }

    // Check `$100 to EUR` or `€50 to USD` without space between currency symbol and number
    final symConvMatch = RegExp(
      r'^([$€£¥₹₩₽฿₫₪₱₺₴₦₿])\s*(.+?)\s+(?:to|in)\s+([a-zA-Z$€£¥₹₩₽฿₫₪₱₺₴₦₿]+)\s*$',
      caseSensitive: false,
    ).firstMatch(exprBody);
    if (symConvMatch != null && settings.useCurrencyConverter) {
      final sym = symConvMatch.group(1)!;
      final amtExpr = symConvMatch.group(2)!;
      final toTok = symConvMatch.group(3)!;
      final amtVal = _evaluatePureMath(
        exprBody: amtExpr,
        currentLineNo: currentLineNo,
        lineValues: lineValues,
        lineDecValues: lineDecValues,
        variables: variables,
        settings: settings,
        userConstMap: userConstMap,
        userFnMap: userFnMap,
        forceDollarAsCurrency: true,
      );
      if (amtVal != null) {
        final currRes = currencyEngine.convert(amtVal.numVal, sym, toTok);
        if (currRes != null) {
          final toCode = currencyEngine.resolveCode(toTok);
          return _EvalVal(
            currRes,
            overrideCurrencySymbol: toCode != null
                ? CurrencyConverterEngine.symbolForCode(toCode)
                : '',
          );
        }
      }
    }

    return _evaluatePureMath(
      exprBody: exprBody,
      currentLineNo: currentLineNo,
      lineValues: lineValues,
      lineDecValues: lineDecValues,
      variables: variables,
      settings: settings,
      userConstMap: userConstMap,
      userFnMap: userFnMap,
    );
  }

  _EvalVal? _evaluatePureMath({
    required String exprBody,
    required int currentLineNo,
    required List<double?> lineValues,
    required List<Decimal?> lineDecValues,
    required Map<String, _EvalVal> variables,
    required AppSettings settings,
    required Map<String, double> userConstMap,
    required Map<String, UserFunction> userFnMap,
    bool forceDollarAsCurrency = false,
  }) {
    final tokens = _tokenizeMath(
      exprBody,
      currentLineNo: currentLineNo,
      lineValues: lineValues,
      variables: variables,
      settings: settings,
      userConstMap: userConstMap,
      userFnMap: userFnMap,
      forceDollarAsCurrency: forceDollarAsCurrency,
    );
    if (tokens.isEmpty) return null;

    final parser = _MathParser(
      tokens: tokens,
      lineValues: lineValues,
      lineDecValues: lineDecValues,
      variables: variables,
      settings: settings,
      userConstMap: userConstMap,
      userFnMap: userFnMap,
      currencyEngine: currencyEngine,
    );

    try {
      final res = parser.parseExpression();
      if (!parser.isAtEnd) return null;
      return res;
    } catch (_) {
      return null;
    }
  }

  List<_Tok> _tokenizeMath(
    String src, {
    required int currentLineNo,
    required List<double?> lineValues,
    required Map<String, _EvalVal> variables,
    required AppSettings settings,
    required Map<String, double> userConstMap,
    required Map<String, UserFunction> userFnMap,
    bool forceDollarAsCurrency = false,
  }) {
    // Strip pure-memo parenthetical comments like `(shipping)`, `(free shipping)`, `(sales tax)`
    final cleaned = _stripMemoParentheses(src, variables, userConstMap, userFnMap);
    final out = <_Tok>[];
    final refSym = settings.lineRefSymbol; // '$' or '#'
    int i = 0;

    while (i < cleaned.length) {
      final ch = cleaned[i];
      if (ch.trim().isEmpty) {
        i++;
        continue;
      }

      // Line reference: ${n} or #{n} or $n / #n
      if (ch == refSym && i + 1 < cleaned.length) {
        if (cleaned[i + 1] == '{') {
          final endBrace = cleaned.indexOf('}', i + 2);
          if (endBrace != -1) {
            final numStr = cleaned.substring(i + 2, endBrace).trim();
            final refLine = int.tryParse(numStr);
            if (refLine != null) {
              out.add(_Tok('ref', cleaned.substring(i, endBrace + 1), i, refLine: refLine));
              i = endBrace + 1;
              continue;
            }
          }
        } else if (RegExp(r'[0-9]').hasMatch(cleaned[i + 1])) {
          int j = i + 1;
          while (j < cleaned.length && RegExp(r'[0-9]').hasMatch(cleaned[j])) {
            j++;
          }
          final hasDecimalAfter = j < cleaned.length && cleaned[j] == '.';
          final refLine = int.tryParse(cleaned.substring(i + 1, j));
          final isValidPriorLine = refLine != null &&
              refLine >= 1 &&
              refLine < currentLineNo &&
              refLine - 1 < lineValues.length &&
              lineValues[refLine - 1] != null;

          // If `$` is used as currency symbol like `$4.99` or `$8(shipping)` when line 8 doesn't exist,
          // treat `$` as currency symbol (skip) rather than broken line ref!
          if (!forceDollarAsCurrency && !hasDecimalAfter && (refSym == '#' || isValidPriorLine)) {
            out.add(_Tok('ref', cleaned.substring(i, j), i, refLine: refLine));
            i = j;
            continue;
          } else if (ch == '\$') {
            // Skip currency symbol '$'
            i++;
            continue;
          }
        }
      }

      // Other currency symbols (€, £, ¥, ₹, etc.) -> skip decorative prefix
      if (CurrencyConverterEngine.symbolAliases.containsKey(ch)) {
        i++;
        continue;
      }

      // Hex 0x, Octal 0o, Binary 0b
      if (ch == '0' && i + 2 < cleaned.length) {
        final next = cleaned[i + 1].toLowerCase();
        if (next == 'x') {
          int j = i + 2;
          while (j < cleaned.length && RegExp(r'[0-9a-fA-F]').hasMatch(cleaned[j])) {
            j++;
          }
          if (j > i + 2) {
            final rawHex = cleaned.substring(i + 2, j);
            final val = BigInt.tryParse(rawHex, radix: 16);
            if (val != null) {
              out.add(_Tok('hex', cleaned.substring(i, j), i,
                  numVal: val.toDouble(), decVal: Decimal.fromBigInt(val)));
              i = j;
              continue;
            }
          }
        } else if (next == 'o') {
          int j = i + 2;
          while (j < cleaned.length && RegExp(r'[0-7]').hasMatch(cleaned[j])) {
            j++;
          }
          if (j > i + 2) {
            final rawOct = cleaned.substring(i + 2, j);
            final val = BigInt.tryParse(rawOct, radix: 8);
            if (val != null) {
              out.add(_Tok('oct', cleaned.substring(i, j), i,
                  numVal: val.toDouble(), decVal: Decimal.fromBigInt(val)));
              i = j;
              continue;
            }
          }
        } else if (next == 'b') {
          int j = i + 2;
          while (j < cleaned.length && (cleaned[j] == '0' || cleaned[j] == '1')) {
            j++;
          }
          if (j > i + 2) {
            final rawBin = cleaned.substring(i + 2, j);
            final val = BigInt.tryParse(rawBin, radix: 2);
            if (val != null) {
              out.add(_Tok('bin', cleaned.substring(i, j), i,
                  numVal: val.toDouble(), decVal: Decimal.fromBigInt(val)));
              i = j;
              continue;
            }
          }
        }
      }

      // Numbers (including scientific notation 1.5E-10, 1.5E+10)
      if (RegExp(r'[0-9]').hasMatch(ch) ||
          (ch == '.' && i + 1 < cleaned.length && RegExp(r'[0-9]').hasMatch(cleaned[i + 1]))) {
        int j = i;
        while (j < cleaned.length && RegExp(r'[0-9]').hasMatch(cleaned[j])) {
          j++;
        }
        if (j < cleaned.length && cleaned[j] == '.') {
          j++;
          while (j < cleaned.length && RegExp(r'[0-9]').hasMatch(cleaned[j])) {
            j++;
          }
        }
        // Check scientific notation E/e
        if (j < cleaned.length && (cleaned[j] == 'e' || cleaned[j] == 'E')) {
          int k = j + 1;
          if (k < cleaned.length && (cleaned[k] == '+' || cleaned[k] == '-')) {
            k++;
          }
          int expStart = k;
          while (k < cleaned.length && RegExp(r'[0-9]').hasMatch(cleaned[k])) {
            k++;
          }
          if (k > expStart) {
            j = k;
          }
        }

        final numText = cleaned.substring(i, j);
        final dv = double.tryParse(numText);
        final decV = Decimal.tryParse(numText);
        if (dv != null) {
          out.add(_Tok('num', numText, i, numVal: dv, decVal: decV));
          i = j;

          // Handle immediately attached `5P2` or `5C2` combinatorics
          if (i < cleaned.length && (cleaned[i] == 'P' || cleaned[i] == 'C')) {
            if (i + 1 < cleaned.length && RegExp(r'[0-9(]').hasMatch(cleaned[i + 1])) {
              out.add(_Tok('sym', cleaned[i], i));
              i++;
            }
          } else {
            // Skip glued text annotation like `10packs` or `298JPY`
            while (i < cleaned.length && RegExp(r'[a-zA-Z]').hasMatch(cleaned[i])) {
              // Wait: stop if next letters form a known operator or function or variable?
              final rem = cleaned.substring(i);
              final wordMatch = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*').firstMatch(rem);
              if (wordMatch != null) {
                final w = wordMatch.group(0)!;
                final lw = w.toLowerCase();
                if (lw == 'mod' ||
                    lw == 'xor' ||
                    lw == 'and' ||
                    lw == 'or' ||
                    _builtinFunctions.contains(lw) ||
                    userFnMap.containsKey(lw) ||
                    variables.containsKey(w) ||
                    userConstMap.containsKey(lw) ||
                    lw == 'pi') {
                  break;
                }
                i += w.length;
              } else {
                break;
              }
            }
          }
          continue;
        }
      }

      // Pi symbol
      if (ch == 'π') {
        out.add(_Tok('id', 'π', i));
        i++;
        continue;
      }

      // Square root symbol √
      if (ch == '√') {
        out.add(_Tok('sym', '√', i));
        i++;
        continue;
      }

      // Unicode operators × ÷ −
      if (ch == '×') {
        out.add(_Tok('sym', '*', i));
        i++;
        continue;
      }
      if (ch == '÷') {
        out.add(_Tok('sym', '/', i));
        i++;
        continue;
      }
      if (ch == '−') {
        out.add(_Tok('sym', '-', i));
        i++;
        continue;
      }

      // Two-char shifts
      if (i + 1 < cleaned.length) {
        final two = cleaned.substring(i, i + 2);
        if (two == '<<' || two == '>>') {
          out.add(_Tok('sym', two, i));
          i += 2;
          continue;
        }
      }

      // Single-char symbols
      if ('+-*/^%!&|~(),'.contains(ch)) {
        out.add(_Tok(ch == '%' ? 'pct' : 'sym', ch, i));
        i++;
        continue;
      }

      // Identifiers (functions, operators like mod/XOR/and/or/not, variables, constants, or plain memo words!)
      if (RegExp(r'[a-zA-Z_]').hasMatch(ch)) {
        int j = i + 1;
        while (j < cleaned.length && RegExp(r'[a-zA-Z0-9_]').hasMatch(cleaned[j])) {
          j++;
        }
        final word = cleaned.substring(i, j);
        final lw = word.toLowerCase();

        if (lw == 'mod' || lw == 'xor' || lw == 'and' || lw == 'or' || lw == 'not') {
          out.add(_Tok('sym', lw, i));
        } else if ((word == 'P' || word == 'C') &&
            out.isNotEmpty &&
            j < cleaned.length &&
            RegExp(r'[0-9(]').hasMatch(cleaned[j])) {
          out.add(_Tok('sym', word, i));
        } else if (_builtinFunctions.contains(lw) ||
            userFnMap.containsKey(lw) ||
            variables.containsKey(word) ||
            userConstMap.containsKey(lw) ||
            lw == 'pi' ||
            lw == 'e' ||
            _isUnitOrCurrencyFn(lw, j < cleaned.length && cleaned[j] == '(')) {
          out.add(_Tok('id', word, i));
        } else {
          // Otherwise, ignore memo word like `items`, `packs`, `JPY`, `USD`, `months`!
        }
        i = j;
        continue;
      }

      // Unknown character (skip)
      i++;
    }

    return out;
  }

  bool _isUnitOrCurrencyFn(String lw, bool followedByParen) {
    if (!followedByParen) return false;
    return RegExp(r'^[a-z0-9]+2[a-z0-9]+$').hasMatch(lw) || lw == 'convert';
  }

  String _stripMemoParentheses(
    String s,
    Map<String, _EvalVal> variables,
    Map<String, double> userConstMap,
    Map<String, UserFunction> userFnMap,
  ) {
    // Remove parenthetical phrases like `(shipping)`, `(free shipping)`, `(sales tax)`, `(point redemption)`
    // that contain only letters/spaces and no digits, operators, variables, or constants.
    return s.replaceAllMapped(RegExp(r'\(([a-zA-Z\s\-_]+)\)'), (m) {
      final inner = m.group(1)!.trim();
      final words = inner.split(RegExp(r'\s+'));
      for (final w in words) {
        final lw = w.toLowerCase();
        if (variables.containsKey(w) ||
            userConstMap.containsKey(lw) ||
            userFnMap.containsKey(lw) ||
            lw == 'pi' ||
            lw == 'e') {
          return m.group(0)!;
        }
      }
      return ' ';
    });
  }

  /// Classifies tokens in a single line for live syntax highlighting.
  List<SyntaxSpanToken> highlightLine(
    String line, {
    required AppSettings settings,
    required Set<String> knownVars,
    required List<UserConstant> userConstants,
    required List<UserFunction> userFunctions,
  }) {
    final tokens = <SyntaxSpanToken>[];
    final constNames = userConstants.map((c) => c.name.toLowerCase()).toSet();
    final fnNames = {
      ..._builtinFunctions,
      ...userFunctions.map((f) => f.name.toLowerCase()),
    };

    // Comment handling
    final slashIdx = line.indexOf('//');
    final semiIdx = line.indexOf(';');
    final colonIdx = line.indexOf(':');

    int evalStart = 0;
    int evalEnd = line.length;
    if (slashIdx != -1) evalEnd = math.min(evalEnd, slashIdx);
    if (semiIdx != -1) evalEnd = math.min(evalEnd, semiIdx);
    if (colonIdx != -1 && colonIdx < evalEnd) {
      tokens.add(SyntaxSpanToken(0, colonIdx + 1, SyntaxTokenKind.wordOrComment));
      evalStart = colonIdx + 1;
    }

    final subKw = settings.subtotalKeyword.trim().toLowerCase();
    final evalSlice = line.substring(evalStart, evalEnd).trim().toLowerCase();
    if (evalSlice == subKw || evalSlice == 'total') {
      tokens.add(SyntaxSpanToken(evalStart, evalEnd, SyntaxTokenKind.keyword));
    } else {
      final refSym = RegExp.escape(settings.lineRefSymbol);
      final pattern = RegExp(
        '(0x[0-9a-fA-F]+|0o[0-7]+|0b[01]+|$refSym\\{\\d+\\}|$refSym\\d+|\\d+(?:\\.\\d+)?(?:[eE][+-]?\\d+)?|[a-zA-Z_][a-zA-Z0-9_]*|[+\\-*/^%=!()&|~<>√×÷−@π]+)',
      );
      for (final m in pattern.allMatches(line, evalStart)) {
        if (m.start >= evalEnd) break;
        final end = math.min(m.end, evalEnd);
        final txt = line.substring(m.start, end);
        final lw = txt.toLowerCase();

        SyntaxTokenKind kind;
        if (txt.startsWith(settings.lineRefSymbol) &&
            (txt.length > 1) &&
            (txt[1] == '{' || RegExp(r'\d').hasMatch(txt[1]))) {
          // Check if `$4.99` currency vs `$1` ref
          if (settings.lineRefSymbol == '\$' &&
              end < line.length &&
              line[end] == '.') {
            kind = SyntaxTokenKind.normal;
          } else {
            kind = SyntaxTokenKind.variableOrRef;
          }
        } else if (RegExp(r'^[0-9]').hasMatch(txt)) {
          kind = SyntaxTokenKind.normal;
        } else if (RegExp(r'^[+\-*/^%=!()&|~<>√×÷−@]+$').hasMatch(txt)) {
          kind = SyntaxTokenKind.operatorOrSymbol;
        } else if (fnNames.contains(lw) ||
            _reservedIds.contains(lw) ||
            txt == 'π' ||
            lw == 'pi') {
          kind = SyntaxTokenKind.keyword;
        } else if (knownVars.contains(txt) || constNames.contains(lw)) {
          kind = SyntaxTokenKind.variableOrRef;
        } else {
          // Plain word/memo (like Amazon, packs, shipping) -> green!
          kind = SyntaxTokenKind.wordOrComment;
        }
        tokens.add(SyntaxSpanToken(m.start, end, kind));
      }
    }

    if (evalEnd < line.length) {
      tokens.add(SyntaxSpanToken(evalEnd, line.length, SyntaxTokenKind.wordOrComment));
    }
    return tokens;
  }

  /// Automatically updates line references (`$n` / `#n` / `${n}`) when lines are inserted or deleted.
  static String remapLineReferences(
    String oldText,
    String newText,
    String refSymbol,
  ) {
    if (oldText.trim().isEmpty) return newText;
    final oldLines = oldText.split('\n');
    final newLines = newText.split('\n');
    if (oldLines.length == newLines.length) return newText;

    // Find first differing line index (0-based)
    int prefix = 0;
    while (prefix < oldLines.length &&
        prefix < newLines.length &&
        oldLines[prefix] == newLines[prefix]) {
      prefix++;
    }

    int oldEnd = oldLines.length - 1;
    int newEnd = newLines.length - 1;
    while (oldEnd >= prefix &&
        newEnd >= prefix &&
        oldLines[oldEnd] == newLines[newEnd]) {
      oldEnd--;
      newEnd--;
    }

    final delta = newLines.length - oldLines.length;
    final pivotLine1Based = prefix + 1;
    final esc = RegExp.escape(refSymbol);
    final refRe = RegExp('$esc(\\{(\\d+)\\}|(\\d+))');

    final updated = <String>[];
    for (int i = 0; i < newLines.length; i++) {
      String line = newLines[i];
      // Never remap references inside newly typed/pasted lines.
      if (i >= prefix && i <= newEnd) {
        updated.add(line);
        continue;
      }
      final originalLineNo1Based = i < prefix ? (i + 1) : (i + 1 - delta);
      line = line.replaceAllMapped(refRe, (m) {
        final braced = m.group(2);
        final numStr = braced ?? m.group(3)!;
        final n = int.tryParse(numStr);
        if (n == null) return m.group(0)!;
        // Skip decimal currency like $4.99
        if (braced == null &&
            refSymbol == '\$' &&
            m.end < line.length &&
            line[m.end] == '.') {
          return m.group(0)!;
        }
        if (n >= pivotLine1Based &&
            n <= oldLines.length &&
            n < originalLineNo1Based) {
          final shifted = n + delta;
          if (shifted >= 1) {
            return braced != null
                ? '$refSymbol{$shifted}'
                : '$refSymbol$shifted';
          }
        }
        return m.group(0)!;
      });
      updated.add(line);
    }
    return updated.join('\n');
  }

  /// Formats expressions neatly (Insert spacing around binary operators).
  static String formatExpressionSheet(String text) {
    final lines = text.split('\n');
    return lines.map(_formatSingleLine).join('\n');
  }

  static String _formatSingleLine(String line) {
    if (line.trim().isEmpty) return line;
    final slashIdx = line.indexOf('//');
    final semiIdx = line.indexOf(';');
    final colonIdx = line.indexOf(':');

    int start = 0;
    int end = line.length;
    if (slashIdx != -1) end = math.min(end, slashIdx);
    if (semiIdx != -1) end = math.min(end, semiIdx);
    if (colonIdx != -1 && colonIdx < end) start = colonIdx + 1;

    final prefix = line.substring(0, start);
    var body = line.substring(start, end);
    final suffix = line.substring(end);

    // Protect scientific notation like 1.5E-10 and 1.5E+10
    body = body.replaceAllMapped(RegExp(r'(\d)([eE][+-])(\d)'), (m) {
      return '${m.group(1)}__EXP_${m.group(2) == 'e+' || m.group(2) == 'E+' ? 'PLUS' : 'MINUS'}__${m.group(3)}';
    });

    body = body.replaceAll(RegExp(r'\s*([+\-*/^=])\s*'), ' \$1 ');
    // Fix leading unary minus after open paren or start
    body = body.replaceAll(RegExp(r'^\s*-\s+'), '-');
    body = body.replaceAll(RegExp(r'\(\s*-\s+'), '(-');
    body = body.replaceAll(RegExp(r'([+\-*/=])\s+-\s+'), '\$1 -');
    body = body.replaceAll(RegExp(r'__EXP_PLUS__'), 'E+');
    body = body.replaceAll(RegExp(r'__EXP_MINUS__'), 'E-');
    body = body.replaceAll(RegExp(r'  +'), ' ').trim();

    if (prefix.isNotEmpty && !prefix.endsWith(' ')) {
      return '$prefix $body$suffix';
    }
    return '$prefix$body$suffix';
  }

  /// Formats a numeric answer according to decimalPlaces, roundingBehavior, fixDecimalPlaces, and resultDisplayFormat.
  static String formatNumber(
    double value,
    AppSettings settings, {
    Decimal? dec,
    int? overrideDecimals,
    RoundingBehavior? overrideRounding,
    bool? overrideFixed,
    String? overrideCurrencySymbol,
    bool includeCurrency = true,
  }) {
    if (value.isNaN || value.isInfinite) return '';
    if (value == -0.0) value = 0.0;

    final decimals = overrideDecimals ?? settings.decimalPlaces;
    final rounding = overrideRounding ?? settings.roundingBehavior;
    final fixed = overrideFixed ?? settings.fixDecimalPlaces;

    final rounded = _roundDouble(value, decimals, rounding);
    String raw;
    if (dec != null && settings.highPrecision) {
      raw = _formatDecimalExact(dec, decimals, rounding, fixed);
    } else {
      raw = rounded.toStringAsFixed(decimals);
      if (!fixed && raw.contains('.')) {
        raw = raw.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
      }
    }
    if (raw == '-0') raw = '0';

    final grouped = _applyGroupingAndSeparators(raw, settings.resultDisplayFormat);
    if (!includeCurrency) return grouped;
    final sym = overrideCurrencySymbol ??
        CurrencyConverterEngine.symbolForCode(settings.displayCurrencyCode);
    return CurrencyConverterEngine.formatWithSymbol(grouped, sym);
  }

  static double _roundDouble(
      double value, int places, RoundingBehavior behavior) {
    final factor = math.pow(10.0, places).toDouble();
    final scaled = value * factor;
    if (scaled.isInfinite || scaled.isNaN) return value;
    final double r;
    switch (behavior) {
      case RoundingBehavior.halfUp:
        r = scaled >= 0
            ? (scaled + 0.5 + 1e-12).floorToDouble()
            : (scaled - 0.5 - 1e-12).ceilToDouble();
      case RoundingBehavior.roundUp:
        r = scaled >= 0 ? scaled.ceilToDouble() : scaled.floorToDouble();
      case RoundingBehavior.roundDown:
        r = scaled.truncateToDouble();
      case RoundingBehavior.halfEven:
        r = scaled.roundToDouble();
    }
    return r / factor;
  }

  static String _formatDecimalExact(
      Decimal d, int places, RoundingBehavior behavior, bool fixed) {
    final scale = Decimal.fromInt(10).pow(places).toDecimal();
    final scaled = d * scale;
    Decimal roundedScaled;
    switch (behavior) {
      case RoundingBehavior.halfUp:
        roundedScaled = scaled.round();
      case RoundingBehavior.roundUp:
        roundedScaled = scaled >= Decimal.zero ? scaled.ceil() : scaled.floor();
      case RoundingBehavior.roundDown:
        roundedScaled = scaled.truncate();
      case RoundingBehavior.halfEven:
        roundedScaled = scaled.round();
    }
    final res = (roundedScaled / scale).toDecimal(scaleOnInfinitePrecision: places);
    String str = fixed ? res.toStringAsFixed(places) : res.toString();
    if (!fixed && str.contains('.')) {
      str = str.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return str;
  }

  static String _applyGroupingAndSeparators(
      String plain, ResultDisplayFormat fmt) {
    bool neg = plain.startsWith('-');
    String body = neg ? plain.substring(1) : plain;
    final parts = body.split('.');
    final intPart = parts[0];
    final fracPart = parts.length > 1 ? parts[1] : '';

    final String groupSep;
    final String decSep;
    switch (fmt) {
      case ResultDisplayFormat.commaDot:
      case ResultDisplayFormat.indianCommaDot:
        groupSep = ',';
        decSep = '.';
      case ResultDisplayFormat.thinSpaceDot:
        groupSep = '\u2009'; // Thin space (v2.25.x)
        decSep = '.';
      case ResultDisplayFormat.plainDot:
        groupSep = '';
        decSep = '.';
      case ResultDisplayFormat.dotComma:
        groupSep = '.';
        decSep = ',';
      case ResultDisplayFormat.spaceComma:
        groupSep = ' ';
        decSep = ',';
    }

    String groupedInt = intPart;
    if (groupSep.isNotEmpty && intPart.length > 3) {
      if (fmt == ResultDisplayFormat.indianCommaDot) {
        final last3 = intPart.substring(intPart.length - 3);
        var rest = intPart.substring(0, intPart.length - 3);
        final groups = <String>[last3];
        while (rest.length > 2) {
          groups.insert(0, rest.substring(rest.length - 2));
          rest = rest.substring(0, rest.length - 2);
        }
        if (rest.isNotEmpty) groups.insert(0, rest);
        groupedInt = groups.join(groupSep);
      } else {
        final sb = StringBuffer();
        int count = 0;
        for (int i = intPart.length - 1; i >= 0; i--) {
          sb.write(intPart[i]);
          count++;
          if (count % 3 == 0 && i > 0) {
            sb.write(groupSep);
          }
        }
        groupedInt = sb.toString().split('').reversed.join();
      }
    }

    final res = fracPart.isEmpty ? groupedInt : '$groupedInt$decSep$fracPart';
    return neg ? '-$res' : res;
  }

  static String formatHex(double value) {
    final iv = value.round();
    final sign = iv < 0 ? '-' : '';
    final hex = iv.abs().toRadixString(16);
    final padded = hex.length.isOdd ? '0$hex' : hex;
    final groups = <String>[];
    for (int i = 0; i < padded.length; i += 2) {
      groups.add(padded.substring(i, i + 2));
    }
    return '$sign${groups.join(' ')}';
  }

  static String formatBinary(double value) {
    final iv = value.round();
    final sign = iv < 0 ? '-' : '';
    final bin = iv.abs().toRadixString(2);
    final rem = bin.length % 4;
    final padded = rem == 0 ? bin : '${'0' * (4 - rem)}$bin';
    final groups = <String>[];
    for (int i = 0; i < padded.length; i += 4) {
      groups.add(padded.substring(i, i + 4));
    }
    return '$sign${groups.join(' ')}';
  }

  static String formatOctal(double value) {
    final iv = value.round();
    final sign = iv < 0 ? '-' : '';
    return '${sign}0o${iv.abs().toRadixString(8)}';
  }
}

class _MathParser {
  final List<_Tok> tokens;
  final List<double?> lineValues;
  final List<Decimal?> lineDecValues;
  final Map<String, _EvalVal> variables;
  final AppSettings settings;
  final Map<String, double> userConstMap;
  final Map<String, UserFunction> userFnMap;
  final CurrencyConverterEngine currencyEngine;

  int pos = 0;

  _MathParser({
    required this.tokens,
    required this.lineValues,
    required this.lineDecValues,
    required this.variables,
    required this.settings,
    required this.userConstMap,
    required this.userFnMap,
    required this.currencyEngine,
  });

  bool get isAtEnd => pos >= tokens.length;
  _Tok? get peek => isAtEnd ? null : tokens[pos];

  bool matchSym(String sym) {
    if (!isAtEnd && tokens[pos].kind == 'sym' && tokens[pos].text == sym) {
      pos++;
      return true;
    }
    return false;
  }

  _EvalVal parseExpression() => parseBitOr();

  _EvalVal parseBitOr() {
    var left = parseBitXor();
    while (!isAtEnd &&
        tokens[pos].kind == 'sym' &&
        (tokens[pos].text == '|' || tokens[pos].text == 'or')) {
      pos++;
      final right = parseBitXor();
      final iv = left.numVal.toInt() | right.numVal.toInt();
      left = _EvalVal(iv.toDouble(), decVal: Decimal.fromInt(iv));
    }
    return left;
  }

  _EvalVal parseBitXor() {
    var left = parseBitAnd();
    while (!isAtEnd && tokens[pos].kind == 'sym' && tokens[pos].text == 'xor') {
      pos++;
      final right = parseBitAnd();
      final iv = left.numVal.toInt() ^ right.numVal.toInt();
      left = _EvalVal(iv.toDouble(), decVal: Decimal.fromInt(iv));
    }
    return left;
  }

  _EvalVal parseBitAnd() {
    var left = parseShift();
    while (!isAtEnd &&
        tokens[pos].kind == 'sym' &&
        (tokens[pos].text == '&' || tokens[pos].text == 'and')) {
      pos++;
      final right = parseShift();
      final iv = left.numVal.toInt() & right.numVal.toInt();
      left = _EvalVal(iv.toDouble(), decVal: Decimal.fromInt(iv));
    }
    return left;
  }

  _EvalVal parseShift() {
    var left = parseAddSub();
    while (!isAtEnd &&
        tokens[pos].kind == 'sym' &&
        (tokens[pos].text == '<<' || tokens[pos].text == '>>')) {
      final op = tokens[pos++].text;
      final right = parseAddSub();
      final iv = op == '<<'
          ? (left.numVal.toInt() << right.numVal.toInt())
          : (left.numVal.toInt() >> right.numVal.toInt());
      left = _EvalVal(iv.toDouble(), decVal: Decimal.fromInt(iv));
    }
    return left;
  }

  _EvalVal parseAddSub() {
    var left = parseMulDiv();
    while (!isAtEnd &&
        tokens[pos].kind == 'sym' &&
        (tokens[pos].text == '+' || tokens[pos].text == '-')) {
      final op = tokens[pos++].text;
      final right = parseMulDiv();

      // CalcNote percentage rule:
      // 1000 + 8% => 1080; 2500 - 20% => 2000; 1000 + (8% + 2%) => 1100
      if (left.isPercent && right.isPercent) {
        final v = op == '+' ? left.numVal + right.numVal : left.numVal - right.numVal;
        final d = settings.highPrecision
            ? (op == '+'
                ? left.asDecimal + right.asDecimal
                : left.asDecimal - right.asDecimal)
            : null;
        left = _EvalVal(v, decVal: d, isPercent: true);
      } else if (right.isPercent) {
        final factor = op == '+' ? (1.0 + right.numVal) : (1.0 - right.numVal);
        final v = left.numVal * factor;
        final d = settings.highPrecision
            ? left.asDecimal *
                (op == '+'
                    ? (Decimal.one + right.asDecimal)
                    : (Decimal.one - right.asDecimal))
            : null;
        left = _EvalVal(v, decVal: d);
      } else {
        final v = op == '+' ? left.numVal + right.numVal : left.numVal - right.numVal;
        final d = settings.highPrecision
            ? (op == '+'
                ? left.asDecimal + right.asDecimal
                : left.asDecimal - right.asDecimal)
            : null;
        left = _EvalVal(v, decVal: d);
      }
    }
    return left;
  }

  _EvalVal parseMulDiv() {
    var left = parseImplicitMul();
    while (!isAtEnd &&
        tokens[pos].kind == 'sym' &&
        (tokens[pos].text == '*' ||
            tokens[pos].text == '/' ||
            tokens[pos].text == 'mod')) {
      final op = tokens[pos++].text;
      final right = parseImplicitMul();
      if (op == '*') {
        final v = left.numVal * right.numVal;
        final d = settings.highPrecision ? left.asDecimal * right.asDecimal : null;
        left = _EvalVal(v, decVal: d);
      } else if (op == '/') {
        if (right.numVal == 0) throw StateError('Div by zero');
        final v = left.numVal / right.numVal;
        Decimal? d;
        if (settings.highPrecision && right.asDecimal != Decimal.zero) {
          d = (left.asDecimal / right.asDecimal)
              .toDecimal(scaleOnInfinitePrecision: settings.decimalPlaces + 10);
        }
        left = _EvalVal(v, decVal: d);
      } else {
        if (right.numVal == 0) throw StateError('Mod by zero');
        final v = left.numVal % right.numVal;
        final d = settings.highPrecision ? left.asDecimal % right.asDecimal : null;
        left = _EvalVal(v, decVal: d);
      }
    }
    return left;
  }

  _EvalVal parseImplicitMul() {
    var left = parsePower();
    while (!isAtEnd && _canStartImplicitTerm(peek!)) {
      final right = parsePower();
      final v = left.numVal * right.numVal;
      final d = settings.highPrecision ? left.asDecimal * right.asDecimal : null;
      left = _EvalVal(v, decVal: d);
    }
    return left;
  }

  bool _canStartImplicitTerm(_Tok t) {
    if (t.kind == 'num' ||
        t.kind == 'hex' ||
        t.kind == 'oct' ||
        t.kind == 'bin' ||
        t.kind == 'ref' ||
        t.kind == 'id') {
      return true;
    }
    if (t.kind == 'sym' && (t.text == '(' || t.text == '√')) {
      return true;
    }
    return false;
  }

  _EvalVal parsePower() {
    var left = parseComb();
    if (matchSym('^')) {
      final right = parsePower();
      final v = math.pow(left.numVal, right.numVal).toDouble();
      Decimal? d;
      if (settings.highPrecision &&
          right.numVal == right.numVal.truncateToDouble() &&
          right.numVal >= 0 &&
          right.numVal <= 1000) {
        d = left.asDecimal.pow(right.numVal.toInt()).toDecimal();
      }
      return _EvalVal(v, decVal: d);
    }
    return left;
  }

  _EvalVal parseComb() {
    var left = parseUnary();
    while (!isAtEnd &&
        tokens[pos].kind == 'sym' &&
        (tokens[pos].text == 'P' || tokens[pos].text == 'C')) {
      final op = tokens[pos++].text;
      final right = parseUnary();
      final n = left.numVal.round();
      final r = right.numVal.round();
      final res = op == 'P' ? _nPr(n, r) : _nCr(n, r);
      left = _EvalVal(res.toDouble(), decVal: Decimal.fromBigInt(res));
    }
    return left;
  }

  _EvalVal parseUnary() {
    if (matchSym('+')) return parseUnary();
    if (matchSym('-')) {
      final v = parseUnary();
      return _EvalVal(-v.numVal,
          decVal: v.decVal != null ? -v.decVal! : null, isPercent: v.isPercent);
    }
    if (matchSym('~') || matchSym('not')) {
      final v = parseUnary();
      final iv = ~v.numVal.toInt();
      return _EvalVal(iv.toDouble(), decVal: Decimal.fromInt(iv));
    }
    if (matchSym('√')) {
      final v = parseUnary();
      if (v.numVal < 0) throw StateError('Sqrt of negative');
      return _EvalVal(math.sqrt(v.numVal));
    }
    return parsePostfix();
  }

  _EvalVal parsePostfix() {
    var val = parsePrimary();
    while (!isAtEnd) {
      if (tokens[pos].kind == 'sym' && tokens[pos].text == '!') {
        pos++;
        final n = val.numVal.round();
        final f = _factorial(n);
        val = _EvalVal(f.toDouble(), decVal: Decimal.fromBigInt(f));
      } else if (tokens[pos].kind == 'pct') {
        pos++;
        final v = val.numVal / 100.0;
        final d = settings.highPrecision
            ? (val.asDecimal / Decimal.fromInt(100))
                .toDecimal(scaleOnInfinitePrecision: settings.decimalPlaces + 10)
            : null;
        val = _EvalVal(v, decVal: d, isPercent: true);
      } else {
        break;
      }
    }
    return val;
  }

  _EvalVal parsePrimary() {
    if (isAtEnd) throw StateError('Unexpected EOF');
    final t = tokens[pos];

    if (t.kind == 'num' || t.kind == 'hex' || t.kind == 'oct' || t.kind == 'bin') {
      pos++;
      return _EvalVal(t.numVal!, decVal: t.decVal);
    }

    if (t.kind == 'ref') {
      pos++;
      final lineNum = t.refLine!;
      final idx = lineNum - 1;
      if (idx < 0 || idx >= lineValues.length || lineValues[idx] == null) {
        throw StateError('Invalid ref $lineNum');
      }
      return _EvalVal(
        lineValues[idx]!,
        decVal: idx < lineDecValues.length ? lineDecValues[idx] : null,
        lineRefNumber: lineNum,
      );
    }

    if (matchSym('(')) {
      final inner = parseExpression();
      if (!matchSym(')')) throw StateError('Expected )');
      return inner;
    }

    if (t.kind == 'id') {
      pos++;
      final name = t.text;
      final lw = name.toLowerCase();

      // Function call
      if (matchSym('(')) {
        final argExprs = <_EvalVal>[];
        if (!matchSym(')')) {
          do {
            argExprs.add(parseExpression());
          } while (matchSym(','));
          if (!matchSym(')')) throw StateError('Expected )');
        }
        return _evalFunctionCall(lw, argExprs);
      }

      // Constants & variables
      if (name == 'π' || lw == 'pi') {
        return const _EvalVal(math.pi);
      }
      if (lw == 'e') {
        return const _EvalVal(math.e);
      }
      if (variables.containsKey(name)) {
        return variables[name]!;
      }
      if (userConstMap.containsKey(lw)) {
        final v = userConstMap[lw]!;
        return _EvalVal(v, decVal: Decimal.tryParse(v.toString()));
      }
      throw StateError('Unknown identifier $name');
    }

    throw StateError('Unexpected token ${t.text}');
  }

  double _toRad(double x) {
    switch (settings.angleUnit) {
      case AngleUnit.degrees:
        return x * math.pi / 180.0;
      case AngleUnit.radians:
        return x;
      case AngleUnit.gradians:
        return x * math.pi / 200.0;
    }
  }

  double _fromRad(double r) {
    switch (settings.angleUnit) {
      case AngleUnit.degrees:
        return r * 180.0 / math.pi;
      case AngleUnit.radians:
        return r;
      case AngleUnit.gradians:
        return r * 200.0 / math.pi;
    }
  }

  _EvalVal _evalFunctionCall(String lw, List<_EvalVal> args) {
    // Check user-defined JS function first
    if (userFnMap.containsKey(lw)) {
      final uf = userFnMap[lw]!;
      final interp = JsInterpreter(
        lineValues: lineValues,
        toRad: _toRad,
        fromRad: _fromRad,
      );
      final jsArgs = args
          .map((a) => JsArgValue(
                numericValue: a.numVal,
                lineRefNumber: a.lineRefNumber,
                isLineRef: a.lineRefNumber != null,
              ))
          .toList();
      final res = interp.executeFunction(
        bodyCode: uf.bodyCode,
        paramNames: uf.parameters.map((p) => p.name).toList(),
        args: jsArgs,
      );
      if (res == null) throw StateError('JS returned null');
      return _EvalVal(res);
    }

    double a(int i) => i < args.length ? args[i].numVal : 0.0;

    // Aggregate functions supporting BOTH list of values and `fn($1, $6)` range
    if (['sum', 'avg', 'max', 'min', 'var', 'stdev', 'median'].contains(lw)) {
      final vals = _expandAggregateArgs(args);
      if (vals.isEmpty) throw StateError('Empty aggregate');
      switch (lw) {
        case 'sum':
          return _EvalVal(vals.reduce((x, y) => x + y));
        case 'avg':
          return _EvalVal(vals.reduce((x, y) => x + y) / vals.length);
        case 'max':
          return _EvalVal(vals.reduce(math.max));
        case 'min':
          return _EvalVal(vals.reduce(math.min));
        case 'var':
          final mean = vals.reduce((x, y) => x + y) / vals.length;
          final sq = vals.map((v) => math.pow(v - mean, 2)).reduce((x, y) => x + y);
          return _EvalVal(sq / vals.length);
        case 'stdev':
          final mean = vals.reduce((x, y) => x + y) / vals.length;
          final sq = vals.map((v) => math.pow(v - mean, 2)).reduce((x, y) => x + y);
          return _EvalVal(math.sqrt(sq / vals.length));
        case 'median':
          final sorted = [...vals]..sort();
          final mid = sorted.length ~/ 2;
          return _EvalVal(sorted.length.isOdd
              ? sorted[mid]
              : (sorted[mid - 1] + sorted[mid]) / 2.0);
      }
    }

    switch (lw) {
      case 'sin':
        return _EvalVal(math.sin(_toRad(a(0))));
      case 'asin':
        return _EvalVal(_fromRad(math.asin(a(0))));
      case 'sinh':
        return _EvalVal((math.exp(a(0)) - math.exp(-a(0))) / 2.0);
      case 'cos':
        return _EvalVal(math.cos(_toRad(a(0))));
      case 'acos':
        return _EvalVal(_fromRad(math.acos(a(0))));
      case 'cosh':
        return _EvalVal((math.exp(a(0)) + math.exp(-a(0))) / 2.0);
      case 'tan':
        return _EvalVal(math.tan(_toRad(a(0))));
      case 'atan':
        return _EvalVal(_fromRad(math.atan(a(0))));
      case 'tanh':
        final ep = math.exp(a(0));
        final en = math.exp(-a(0));
        return _EvalVal((ep - en) / (ep + en));
      case 'log':
      case 'log10':
        return _EvalVal(math.log(a(0)) / math.ln10);
      case 'log2':
        return _EvalVal(math.log(a(0)) / math.ln2);
      case 'ln':
        return _EvalVal(math.log(a(0)));
      case 'exp':
        return _EvalVal(math.exp(a(0)));
      case 'sqrt':
        return _EvalVal(math.sqrt(a(0)));
      case 'cbrt':
        final x = a(0);
        return _EvalVal(x < 0
            ? -math.pow(-x, 1.0 / 3.0).toDouble()
            : math.pow(x, 1.0 / 3.0).toDouble());
      case 'abs':
        return _EvalVal(a(0).abs());
      case 'pow':
        return _EvalVal(math.pow(a(0), a(1)).toDouble());
      case 'round':
        return _EvalVal(CalcEngine._roundDouble(a(0), 0, RoundingBehavior.halfUp));
      case 'rhup':
        return _EvalVal(
            CalcEngine._roundDouble(a(0), a(1).toInt(), RoundingBehavior.halfUp));
      case 'ceil':
        return _EvalVal(a(0).ceilToDouble());
      case 'rup':
        return _EvalVal(
            CalcEngine._roundDouble(a(0), a(1).toInt(), RoundingBehavior.roundUp));
      case 'floor':
        return _EvalVal(a(0).floorToDouble());
      case 'rdown':
        return _EvalVal(
            CalcEngine._roundDouble(a(0), a(1).toInt(), RoundingBehavior.roundDown));
      case 'pmt':
        return _EvalVal(_calcPmt(
          a(0),
          a(1),
          a(2),
          args.length > 3 ? a(3) : 0.0,
          args.length > 4 ? a(4).toInt() : 0,
        ));
      case 'fv':
        return _EvalVal(_calcFv(
          a(0),
          a(1),
          a(2),
          args.length > 3 ? a(3) : 0.0,
          args.length > 4 ? a(4).toInt() : 0,
        ));
      case 'pv':
        return _EvalVal(_calcPv(
          a(0),
          a(1),
          a(2),
          args.length > 3 ? a(3) : 0.0,
          args.length > 4 ? a(4).toInt() : 0,
        ));
      case 'ipmt':
        return _EvalVal(_calcIpmt(
          a(0),
          a(1),
          a(2),
          a(3),
          args.length > 4 ? a(4) : 0.0,
          args.length > 5 ? a(5).toInt() : 0,
        ));
      case 'ppmt':
        final r = a(0);
        final per = a(1);
        final nper = a(2);
        final pv = a(3);
        final fv = args.length > 4 ? a(4) : 0.0;
        final type = args.length > 5 ? a(5).toInt() : 0;
        return _EvalVal(
            _calcPmt(r, nper, pv, fv, type) - _calcIpmt(r, per, nper, pv, fv, type));
      case 'nper':
        return _EvalVal(_calcNper(
          a(0),
          a(1),
          a(2),
          args.length > 3 ? a(3) : 0.0,
          args.length > 4 ? a(4).toInt() : 0,
        ));
      case 'rate':
        return _EvalVal(_calcRate(
          a(0),
          a(1),
          a(2),
          args.length > 3 ? a(3) : 0.0,
          args.length > 4 ? a(4).toInt() : 0,
          args.length > 5 ? a(5) : 0.1,
        ));
    }

    // Check `from2to(val)` unit or currency conversion helper
    final twoMatch = RegExp(r'^([a-z0-9]+)2([a-z0-9]+)$').firstMatch(lw);
    if (twoMatch != null && args.isNotEmpty) {
      final f = twoMatch.group(1)!;
      final t = twoMatch.group(2)!;
      final u = UnitConverterEngine.convert(a(0), f, t);
      if (u != null) return _EvalVal(u);
      if (settings.useCurrencyConverter) {
        final c = currencyEngine.convert(a(0), f, t);
        if (c != null) return _EvalVal(c);
      }
    }

    throw StateError('Unknown function $lw');
  }

  List<double> _expandAggregateArgs(List<_EvalVal> args) {
    if (args.length == 2 &&
        args[0].lineRefNumber != null &&
        args[1].lineRefNumber != null) {
      final start = math.min(args[0].lineRefNumber!, args[1].lineRefNumber!);
      final end = math.max(args[0].lineRefNumber!, args[1].lineRefNumber!);
      final out = <double>[];
      for (int line = start; line <= end; line++) {
        final idx = line - 1;
        if (idx >= 0 && idx < lineValues.length && lineValues[idx] != null) {
          out.add(lineValues[idx]!);
        }
      }
      return out;
    }
    return args.map((a) => a.numVal).toList();
  }

  double _calcPmt(double rate, double nper, double pv, double fv, int type) {
    if (rate == 0) return -(pv + fv) / nper;
    final pvif = math.pow(1 + rate, nper).toDouble();
    double pmt = rate / (pvif - 1) * -(pv * pvif + fv);
    if (type == 1) pmt /= (1 + rate);
    return pmt;
  }

  double _calcFv(double rate, double nper, double pmt, double pv, int type) {
    if (rate == 0) return -(pv + pmt * nper);
    final pvif = math.pow(1 + rate, nper).toDouble();
    final factor = type == 1 ? (1 + rate) : 1.0;
    return -(pv * pvif + pmt * factor * (pvif - 1) / rate);
  }

  double _calcPv(double rate, double nper, double pmt, double fv, int type) {
    if (rate == 0) return -(fv + pmt * nper);
    final pvif = math.pow(1 + rate, nper).toDouble();
    final factor = type == 1 ? (1 + rate) : 1.0;
    return -(fv + pmt * factor * (pvif - 1) / rate) / pvif;
  }

  double _calcIpmt(
      double rate, double per, double nper, double pv, double fv, int type) {
    if (per == 1 && type == 1) return 0.0;
    final pmt = _calcPmt(rate, nper, pv, fv, type);
    double balance = pv;
    final periods = (per - 1).toInt();
    for (int i = 0; i < periods; i++) {
      if (type == 1) {
        balance = (balance + pmt) * (1 + rate);
      } else {
        balance = balance * (1 + rate) + pmt;
      }
    }
    if (type == 1) {
      return (balance + pmt) * rate;
    }
    return balance * rate;
  }

  double _calcNper(double rate, double pmt, double pv, double fv, int type) {
    if (rate == 0) return -(pv + fv) / pmt;
    final z = pmt * (1 + rate * type) / rate;
    return math.log((-fv + z) / (pv + z)) / math.log(1 + rate);
  }

  double _calcRate(
      double nper, double pmt, double pv, double fv, int type, double guess) {
    double r = guess;
    for (int i = 0; i < 64; i++) {
      if (r.abs() < 1e-12) r = 1e-12;
      final t1 = math.pow(1 + r, nper).toDouble();
      final t2 = math.pow(1 + r, nper - 1).toDouble();
      final f = pv * t1 + pmt * (1 + r * type) * (t1 - 1) / r + fv;
      final df = pv * nper * t2 +
          pmt *
              ((1 + r * type) * (nper * t2 * r - (t1 - 1)) / (r * r) +
                  type * (t1 - 1) / r);
      if (df.abs() < 1e-15) break;
      final next = r - f / df;
      if ((next - r).abs() < 1e-10) return next;
      r = next;
    }
    return r;
  }

  BigInt _factorial(int n) {
    if (n < 0 || n > 1000) throw StateError('Invalid factorial');
    BigInt res = BigInt.one;
    for (int i = 2; i <= n; i++) {
      res *= BigInt.from(i);
    }
    return res;
  }

  BigInt _nPr(int n, int r) {
    if (n < 0 || r < 0 || r > n || n > 1000) throw StateError('Invalid nPr');
    BigInt res = BigInt.one;
    for (int i = 0; i < r; i++) {
      res *= BigInt.from(n - i);
    }
    return res;
  }

  BigInt _nCr(int n, int r) {
    if (n < 0 || r < 0 || r > n || n > 1000) throw StateError('Invalid nCr');
    final k = math.min(r, n - r);
    BigInt res = BigInt.one;
    for (int i = 0; i < k; i++) {
      res = (res * BigInt.from(n - i)) ~/ BigInt.from(i + 1);
    }
    return res;
  }
}
