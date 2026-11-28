/// Types of actions a keypad key can trigger.
enum KeypadActionType {
  insertText, // digits, operators, constants, custom actions
  insertFunction, // functions opening parameter popup or inserting `fn()`
  backspace,
  clearAll,
  clearLine,
  enter,
  insertLineRef,
  moveLeft,
  moveRight,
  moveLineStart,
  moveLineEnd,
  selectLineStart,
  selectLineEnd,
  insertSubtotal,
}

class KeypadAction {
  final String id;
  final String label;
  final String insertValue;
  final KeypadActionType type;
  final String category; // Number, Operator, Bitwise Operation, Mathematical Function, Trigonometric Function, Command, Others

  const KeypadAction({
    required this.id,
    required this.label,
    required this.insertValue,
    required this.type,
    required this.category,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'insertValue': insertValue,
        'type': type.index,
        'category': category,
      };

  factory KeypadAction.fromJson(Map<String, dynamic> json) => KeypadAction(
        id: json['id'] as String,
        label: json['label'] as String,
        insertValue: json['insertValue'] as String,
        type: KeypadActionType.values[json['type'] as int],
        category: json['category'] as String? ?? 'Others',
      );
}

class KeypadCell {
  final KeypadAction? main;
  final KeypadAction? sub1; // Top / Swipe Up
  final KeypadAction? sub2; // Bottom / Swipe Down

  const KeypadCell({
    this.main,
    this.sub1,
    this.sub2,
  });

  KeypadCell copyWith({
    KeypadAction? main,
    KeypadAction? sub1,
    KeypadAction? sub2,
    bool clearMain = false,
    bool clearSub1 = false,
    bool clearSub2 = false,
  }) =>
      KeypadCell(
        main: clearMain ? null : (main ?? this.main),
        sub1: clearSub1 ? null : (sub1 ?? this.sub1),
        sub2: clearSub2 ? null : (sub2 ?? this.sub2),
      );

  Map<String, dynamic> toJson() => {
        'main': main?.toJson(),
        'sub1': sub1?.toJson(),
        'sub2': sub2?.toJson(),
      };

  factory KeypadCell.fromJson(Map<String, dynamic> json) => KeypadCell(
        main: json['main'] is Map<String, dynamic>
            ? KeypadAction.fromJson(json['main'] as Map<String, dynamic>)
            : null,
        sub1: json['sub1'] is Map<String, dynamic>
            ? KeypadAction.fromJson(json['sub1'] as Map<String, dynamic>)
            : null,
        sub2: json['sub2'] is Map<String, dynamic>
            ? KeypadAction.fromJson(json['sub2'] as Map<String, dynamic>)
            : null,
      );
}

enum BuiltInPadKind {
  numeric,
  mathematical,
  bitwise,
  unitConverter,
  currencyConverter,
  userLists,
  custom,
}

class KeypadPageConfig {
  final String id;
  final String name;
  final BuiltInPadKind kind;
  final bool enabled;
  final bool isBuiltIn;
  final int primaryColumns; // Boundary between primary & secondary (e.g. 3 of 5)
  final List<KeypadCell> cells; // 20 cells (5x4)

  const KeypadPageConfig({
    required this.id,
    required this.name,
    required this.kind,
    this.enabled = true,
    this.isBuiltIn = true,
    this.primaryColumns = 3,
    this.cells = const [],
  });

  KeypadPageConfig copyWith({
    String? id,
    String? name,
    BuiltInPadKind? kind,
    bool? enabled,
    bool? isBuiltIn,
    int? primaryColumns,
    List<KeypadCell>? cells,
  }) =>
      KeypadPageConfig(
        id: id ?? this.id,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        enabled: enabled ?? this.enabled,
        isBuiltIn: isBuiltIn ?? this.isBuiltIn,
        primaryColumns: primaryColumns ?? this.primaryColumns,
        cells: cells ?? this.cells,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.index,
        'enabled': enabled,
        'isBuiltIn': isBuiltIn,
        'primaryColumns': primaryColumns,
        'cells': cells.map((c) => c.toJson()).toList(),
      };

  factory KeypadPageConfig.fromJson(Map<String, dynamic> json) =>
      KeypadPageConfig(
        id: json['id'] as String,
        name: json['name'] as String,
        kind: BuiltInPadKind.values[json['kind'] as int],
        enabled: json['enabled'] as bool? ?? true,
        isBuiltIn: json['isBuiltIn'] as bool? ?? false,
        primaryColumns: json['primaryColumns'] as int? ?? 3,
        cells: (json['cells'] as List<dynamic>? ?? [])
            .map((e) => KeypadCell.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// All standard keypad actions matching CalcNote Pro's Assign Action menu.
class KeypadActionCatalog {
  // Numbers
  static const a0 = KeypadAction(id: 'num_0', label: '0', insertValue: '0', type: KeypadActionType.insertText, category: 'Number');
  static const a00 = KeypadAction(id: 'num_00', label: '00', insertValue: '00', type: KeypadActionType.insertText, category: 'Number');
  static const a000 = KeypadAction(id: 'num_000', label: '000', insertValue: '000', type: KeypadActionType.insertText, category: 'Number');
  static const a0000 = KeypadAction(id: 'num_0000', label: '0000', insertValue: '0000', type: KeypadActionType.insertText, category: 'Number');
  static const a1 = KeypadAction(id: 'num_1', label: '1', insertValue: '1', type: KeypadActionType.insertText, category: 'Number');
  static const a2 = KeypadAction(id: 'num_2', label: '2', insertValue: '2', type: KeypadActionType.insertText, category: 'Number');
  static const a3 = KeypadAction(id: 'num_3', label: '3', insertValue: '3', type: KeypadActionType.insertText, category: 'Number');
  static const a4 = KeypadAction(id: 'num_4', label: '4', insertValue: '4', type: KeypadActionType.insertText, category: 'Number');
  static const a5 = KeypadAction(id: 'num_5', label: '5', insertValue: '5', type: KeypadActionType.insertText, category: 'Number');
  static const a6 = KeypadAction(id: 'num_6', label: '6', insertValue: '6', type: KeypadActionType.insertText, category: 'Number');
  static const a7 = KeypadAction(id: 'num_7', label: '7', insertValue: '7', type: KeypadActionType.insertText, category: 'Number');
  static const a8 = KeypadAction(id: 'num_8', label: '8', insertValue: '8', type: KeypadActionType.insertText, category: 'Number');
  static const a9 = KeypadAction(id: 'num_9', label: '9', insertValue: '9', type: KeypadActionType.insertText, category: 'Number');
  static const aDot = KeypadAction(id: 'num_dot', label: '.', insertValue: '.', type: KeypadActionType.insertText, category: 'Number');
  static const aComma = KeypadAction(id: 'num_comma', label: ',', insertValue: ', ', type: KeypadActionType.insertText, category: 'Number');
  static const aHexA = KeypadAction(id: 'hex_a', label: 'A', insertValue: 'A', type: KeypadActionType.insertText, category: 'Number');
  static const aHexB = KeypadAction(id: 'hex_b', label: 'B', insertValue: 'B', type: KeypadActionType.insertText, category: 'Number');
  static const aHexC = KeypadAction(id: 'hex_c', label: 'C', insertValue: 'C', type: KeypadActionType.insertText, category: 'Number');
  static const aHexD = KeypadAction(id: 'hex_d', label: 'D', insertValue: 'D', type: KeypadActionType.insertText, category: 'Number');
  static const aHexE = KeypadAction(id: 'hex_e', label: 'E', insertValue: 'E', type: KeypadActionType.insertText, category: 'Number');
  static const aHexF = KeypadAction(id: 'hex_f', label: 'F', insertValue: 'F', type: KeypadActionType.insertText, category: 'Number');
  static const a0x = KeypadAction(id: 'pfx_0x', label: '0x', insertValue: '0x', type: KeypadActionType.insertText, category: 'Number');
  static const a0b = KeypadAction(id: 'pfx_0b', label: '0b', insertValue: '0b', type: KeypadActionType.insertText, category: 'Number');
  static const a0o = KeypadAction(id: 'pfx_0o', label: '0o', insertValue: '0o', type: KeypadActionType.insertText, category: 'Number');

  // Operators
  static const aPlus = KeypadAction(id: 'op_plus', label: '+', insertValue: '+', type: KeypadActionType.insertText, category: 'Operator');
  static const aMinus = KeypadAction(id: 'op_minus', label: '-', insertValue: '-', type: KeypadActionType.insertText, category: 'Operator');
  static const aMul = KeypadAction(id: 'op_mul', label: '×', insertValue: '*', type: KeypadActionType.insertText, category: 'Operator');
  static const aDiv = KeypadAction(id: 'op_div', label: '÷', insertValue: '/', type: KeypadActionType.insertText, category: 'Operator');
  static const aLParen = KeypadAction(id: 'op_lparen', label: '(', insertValue: '(', type: KeypadActionType.insertText, category: 'Operator');
  static const aRParen = KeypadAction(id: 'op_rparen', label: ')', insertValue: ')', type: KeypadActionType.insertText, category: 'Operator');
  static const aParens = KeypadAction(id: 'op_parens', label: '()', insertValue: '()', type: KeypadActionType.insertText, category: 'Operator');
  static const aPercent = KeypadAction(id: 'op_pct', label: '%', insertValue: '%', type: KeypadActionType.insertText, category: 'Operator');
  static const aMod = KeypadAction(id: 'op_mod', label: 'mod', insertValue: 'mod', type: KeypadActionType.insertText, category: 'Operator');
  static const aEq = KeypadAction(id: 'op_eq', label: '=', insertValue: '=', type: KeypadActionType.insertText, category: 'Operator');
  static const aFact = KeypadAction(id: 'op_fact', label: '!', insertValue: '!', type: KeypadActionType.insertText, category: 'Operator');
  static const aNpr = KeypadAction(id: 'op_npr', label: 'nPr', insertValue: 'P', type: KeypadActionType.insertText, category: 'Operator');
  static const aNcr = KeypadAction(id: 'op_ncr', label: 'nCr', insertValue: 'C', type: KeypadActionType.insertText, category: 'Operator');
  static const aPow = KeypadAction(id: 'op_pow', label: '^', insertValue: '^', type: KeypadActionType.insertText, category: 'Operator');
  static const aPow2 = KeypadAction(id: 'op_pow2', label: '^2', insertValue: '^2', type: KeypadActionType.insertText, category: 'Operator');
  static const aPow3 = KeypadAction(id: 'op_pow3', label: '^3', insertValue: '^3', type: KeypadActionType.insertText, category: 'Operator');

  // Bitwise Operations
  static const aAnd = KeypadAction(id: 'bit_and', label: 'and', insertValue: ' & ', type: KeypadActionType.insertText, category: 'Bitwise Operation');
  static const aOr = KeypadAction(id: 'bit_or', label: 'or', insertValue: ' | ', type: KeypadActionType.insertText, category: 'Bitwise Operation');
  static const aNot = KeypadAction(id: 'bit_not', label: 'not', insertValue: '~', type: KeypadActionType.insertText, category: 'Bitwise Operation');
  static const aXor = KeypadAction(id: 'bit_xor', label: 'xor', insertValue: ' XOR ', type: KeypadActionType.insertText, category: 'Bitwise Operation');
  static const aShl = KeypadAction(id: 'bit_shl', label: '<<', insertValue: ' << ', type: KeypadActionType.insertText, category: 'Bitwise Operation');
  static const aShr = KeypadAction(id: 'bit_shr', label: '>>', insertValue: ' >> ', type: KeypadActionType.insertText, category: 'Bitwise Operation');

  // Trigonometric Functions
  static const aSin = KeypadAction(id: 'fn_sin', label: 'sin', insertValue: 'sin', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aAsin = KeypadAction(id: 'fn_asin', label: 'asin', insertValue: 'asin', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aSinh = KeypadAction(id: 'fn_sinh', label: 'sinh', insertValue: 'sinh', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aCos = KeypadAction(id: 'fn_cos', label: 'cos', insertValue: 'cos', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aAcos = KeypadAction(id: 'fn_acos', label: 'acos', insertValue: 'acos', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aCosh = KeypadAction(id: 'fn_cosh', label: 'cosh', insertValue: 'cosh', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aTan = KeypadAction(id: 'fn_tan', label: 'tan', insertValue: 'tan', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aAtan = KeypadAction(id: 'fn_atan', label: 'atan', insertValue: 'atan', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');
  static const aTanh = KeypadAction(id: 'fn_tanh', label: 'tanh', insertValue: 'tanh', type: KeypadActionType.insertFunction, category: 'Trigonometric Function');

  // Mathematical Functions
  static const aLog = KeypadAction(id: 'fn_log', label: 'log', insertValue: 'log', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aLog2 = KeypadAction(id: 'fn_log2', label: 'log2', insertValue: 'log2', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aLn = KeypadAction(id: 'fn_ln', label: 'ln', insertValue: 'ln', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aExp = KeypadAction(id: 'fn_exp', label: 'exp', insertValue: 'exp', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aRound = KeypadAction(id: 'fn_round', label: 'round', insertValue: 'round', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aRhup = KeypadAction(id: 'fn_rhup', label: 'rhup', insertValue: 'rhup', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aCeil = KeypadAction(id: 'fn_ceil', label: 'ceil', insertValue: 'ceil', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aRup = KeypadAction(id: 'fn_rup', label: 'rup', insertValue: 'rup', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aFloor = KeypadAction(id: 'fn_floor', label: 'floor', insertValue: 'floor', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aRdown = KeypadAction(id: 'fn_rdown', label: 'rdown', insertValue: 'rdown', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aAbs = KeypadAction(id: 'fn_abs', label: 'abs', insertValue: 'abs', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aSqrt = KeypadAction(id: 'fn_sqrt', label: '√', insertValue: '√', type: KeypadActionType.insertText, category: 'Mathematical Function');
  static const aCbrt = KeypadAction(id: 'fn_cbrt', label: 'cbrt', insertValue: 'cbrt', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aSum = KeypadAction(id: 'fn_sum', label: 'sum', insertValue: 'sum', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aAvg = KeypadAction(id: 'fn_avg', label: 'avg', insertValue: 'avg', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aMax = KeypadAction(id: 'fn_max', label: 'max', insertValue: 'max', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aMin = KeypadAction(id: 'fn_min', label: 'min', insertValue: 'min', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aVar = KeypadAction(id: 'fn_var', label: 'var', insertValue: 'var', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aStdev = KeypadAction(id: 'fn_stdev', label: 'stdev', insertValue: 'stdev', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aMedian = KeypadAction(id: 'fn_median', label: 'median', insertValue: 'median', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aPmt = KeypadAction(id: 'fn_pmt', label: 'pmt', insertValue: 'pmt', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aFv = KeypadAction(id: 'fn_fv', label: 'fv', insertValue: 'fv', type: KeypadActionType.insertFunction, category: 'Mathematical Function');
  static const aPv = KeypadAction(id: 'fn_pv', label: 'pv', insertValue: 'pv', type: KeypadActionType.insertFunction, category: 'Mathematical Function');

  // Commands
  static const aBackspace = KeypadAction(id: 'cmd_back', label: '⌫', insertValue: '', type: KeypadActionType.backspace, category: 'Command');
  static const aClearAll = KeypadAction(id: 'cmd_clear_all', label: 'clear all', insertValue: '', type: KeypadActionType.clearAll, category: 'Command');
  static const aClearLine = KeypadAction(id: 'cmd_clear_line', label: 'clear line', insertValue: '', type: KeypadActionType.clearLine, category: 'Command');
  static const aEnter = KeypadAction(id: 'cmd_enter', label: '↵', insertValue: '\n', type: KeypadActionType.enter, category: 'Command');
  static const aLineRef = KeypadAction(id: 'cmd_lineref', label: '\$', insertValue: '\$', type: KeypadActionType.insertLineRef, category: 'Command');
  static const aMoveLeft = KeypadAction(id: 'cmd_left', label: '←', insertValue: '', type: KeypadActionType.moveLeft, category: 'Command');
  static const aMoveRight = KeypadAction(id: 'cmd_right', label: '→', insertValue: '', type: KeypadActionType.moveRight, category: 'Command');
  static const aLineStart = KeypadAction(id: 'cmd_home', label: '|←', insertValue: '', type: KeypadActionType.moveLineStart, category: 'Command');
  static const aLineEnd = KeypadAction(id: 'cmd_end', label: '→|', insertValue: '', type: KeypadActionType.moveLineEnd, category: 'Command');
  static const aSelStart = KeypadAction(id: 'cmd_sel_start', label: '⇤', insertValue: '', type: KeypadActionType.selectLineStart, category: 'Command');
  static const aSelEnd = KeypadAction(id: 'cmd_sel_end', label: '⇥', insertValue: '', type: KeypadActionType.selectLineEnd, category: 'Command');

  // Others
  static const aPi = KeypadAction(id: 'const_pi', label: 'π', insertValue: 'π', type: KeypadActionType.insertText, category: 'Others');
  static const aEuler = KeypadAction(id: 'const_e', label: 'e', insertValue: 'e', type: KeypadActionType.insertText, category: 'Others');
  static const aSubtotal = KeypadAction(id: 'kw_subtotal', label: 'ST', insertValue: 'Subtotal', type: KeypadActionType.insertSubtotal, category: 'Others');
  static const aSpace = KeypadAction(id: 'oth_space', label: '␣', insertValue: ' ', type: KeypadActionType.insertText, category: 'Others');
  static const aTo = KeypadAction(id: 'oth_to', label: 'to', insertValue: ' to ', type: KeypadActionType.insertText, category: 'Others');
  static const aComment = KeypadAction(id: 'oth_comment', label: '//', insertValue: '// ', type: KeypadActionType.insertText, category: 'Others');

  static List<KeypadAction> get allStandardActions => [
        a0, a00, a000, a0000, a1, a2, a3, a4, a5, a6, a7, a8, a9,
        aDot, aComma, aHexA, aHexB, aHexC, aHexD, aHexE, aHexF, a0x, a0b, a0o,
        aPlus, aMinus, aMul, aDiv, aLParen, aRParen, aParens, aPercent, aMod, aEq, aFact, aNpr, aNcr, aPow, aPow2, aPow3,
        aAnd, aOr, aNot, aXor, aShl, aShr,
        aSin, aAsin, aSinh, aCos, aAcos, aCosh, aTan, aAtan, aTanh,
        aLog, aLog2, aLn, aExp, aRound, aRhup, aCeil, aRup, aFloor, aRdown, aAbs, aSqrt, aCbrt,
        aSum, aAvg, aMax, aMin, aVar, aStdev, aMedian, aPmt, aFv, aPv,
        aBackspace, aClearAll, aClearLine, aEnter, aLineRef, aMoveLeft, aMoveRight, aLineStart, aLineEnd, aSelStart, aSelEnd,
        aPi, aEuler, aSubtotal, aSpace, aTo, aComment,
      ];

  static List<KeypadPageConfig> defaultKeypads() => [
        KeypadPageConfig(
          id: 'builtin_numeric',
          name: 'Numeric Keypad',
          kind: BuiltInPadKind.numeric,
          enabled: true,
          isBuiltIn: true,
          primaryColumns: 3,
          cells: [
            const KeypadCell(main: a7),
            const KeypadCell(main: a8),
            const KeypadCell(main: a9),
            const KeypadCell(main: aBackspace, sub1: aClearAll, sub2: aClearLine),
            const KeypadCell(main: aEnter, sub1: aLineRef, sub2: aEq),
            const KeypadCell(main: a4),
            const KeypadCell(main: a5),
            const KeypadCell(main: a6),
            const KeypadCell(main: aMul, sub1: aLParen, sub2: aRParen),
            const KeypadCell(main: aDiv, sub1: aPercent, sub2: aMod),
            const KeypadCell(main: a1),
            const KeypadCell(main: a2),
            const KeypadCell(main: a3),
            const KeypadCell(main: aPlus, sub1: aSubtotal, sub2: aComment),
            const KeypadCell(main: aMinus),
            const KeypadCell(main: a0),
            const KeypadCell(main: a00, sub1: a000, sub2: a0000),
            const KeypadCell(main: aDot, sub1: aComma),
            const KeypadCell(main: aMoveLeft, sub1: aLineStart, sub2: aSelStart),
            const KeypadCell(main: aMoveRight, sub1: aLineEnd, sub2: aSelEnd),
          ],
        ),
        KeypadPageConfig(
          id: 'builtin_math',
          name: 'Mathematical Keypad',
          kind: BuiltInPadKind.mathematical,
          enabled: true,
          isBuiltIn: true,
          primaryColumns: 3,
          cells: [
            const KeypadCell(main: aSin, sub1: aAsin, sub2: aSinh),
            const KeypadCell(main: aCos, sub1: aAcos, sub2: aCosh),
            const KeypadCell(main: aTan, sub1: aAtan, sub2: aTanh),
            const KeypadCell(main: aBackspace, sub1: aClearAll, sub2: aClearLine),
            const KeypadCell(main: aEnter, sub1: aLineRef, sub2: aEq),
            const KeypadCell(main: aLog, sub1: aLog2, sub2: aLn),
            const KeypadCell(main: aExp),
            const KeypadCell(main: aMod),
            const KeypadCell(main: aLParen),
            const KeypadCell(main: aRParen),
            const KeypadCell(main: aRound, sub1: aRhup),
            const KeypadCell(main: aCeil, sub1: aRup),
            const KeypadCell(main: aFloor, sub1: aRdown),
            const KeypadCell(main: aFact, sub1: aNpr, sub2: aNcr),
            const KeypadCell(main: aPow, sub1: aPow2, sub2: aPow3),
            const KeypadCell(main: aAbs),
            const KeypadCell(main: aSqrt, sub1: aCbrt),
            const KeypadCell(main: aPi, sub1: aSum, sub2: aAvg),
            const KeypadCell(main: aMoveLeft, sub1: aLineStart, sub2: aSelStart),
            const KeypadCell(main: aMoveRight, sub1: aLineEnd, sub2: aSelEnd),
          ],
        ),
        KeypadPageConfig(
          id: 'builtin_bitwise',
          name: 'Bitwise Operation Keypad',
          kind: BuiltInPadKind.bitwise,
          enabled: true,
          isBuiltIn: true,
          primaryColumns: 3,
          cells: [
            const KeypadCell(main: aHexA),
            const KeypadCell(main: aHexB),
            const KeypadCell(main: aHexC),
            const KeypadCell(main: aBackspace, sub1: aClearAll, sub2: aClearLine),
            const KeypadCell(main: aEnter, sub1: aLineRef, sub2: aEq),
            const KeypadCell(main: aHexD),
            const KeypadCell(main: aHexE),
            const KeypadCell(main: aHexF),
            const KeypadCell(main: aMul, sub1: aLParen, sub2: aRParen),
            const KeypadCell(main: aDiv, sub1: aPercent, sub2: aMod),
            const KeypadCell(main: aAnd),
            const KeypadCell(main: aOr),
            const KeypadCell(main: aNot),
            const KeypadCell(main: aPlus),
            const KeypadCell(main: aMinus),
            const KeypadCell(main: aXor),
            const KeypadCell(main: aShl),
            const KeypadCell(main: aShr),
            const KeypadCell(main: a0x, sub1: a0o),
            const KeypadCell(main: a0b),
          ],
        ),
        const KeypadPageConfig(
          id: 'builtin_currency',
          name: 'Currency Converter Pad',
          kind: BuiltInPadKind.currencyConverter,
          enabled: true,
          isBuiltIn: true,
        ),
        const KeypadPageConfig(
          id: 'builtin_unit',
          name: 'Unit Converter Pad',
          kind: BuiltInPadKind.unitConverter,
          enabled: true,
          isBuiltIn: true,
        ),
        const KeypadPageConfig(
          id: 'builtin_userlists',
          name: 'User-defined Lists Pad',
          kind: BuiltInPadKind.userLists,
          enabled: true,
          isBuiltIn: true,
        ),
      ];
}
