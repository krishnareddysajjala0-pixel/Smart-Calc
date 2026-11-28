import 'dart:math' as math;

class _ReturnSignal implements Exception {
  final dynamic value;
  _ReturnSignal(this.value);
}

class _BreakSignal implements Exception {}

class _ContinueSignal implements Exception {}

class JsArgValue {
  final double? numericValue;
  final int? lineRefNumber;
  final bool isLineRef;

  const JsArgValue({
    this.numericValue,
    this.lineRefNumber,
    this.isLineRef = false,
  });
}

/// Safe pure-Dart JavaScript subset interpreter for CalcNote User-Defined Functions.
/// Supports: var/let/const, arithmetic, comparisons, logical ops, ternary, if/else,
/// for/while loops, arrays & .forEach/.length/.push, Math.*, JSON.parse (basic),
/// parseInt/parseFloat, and CalcNote helpers: val(x), vals(x, y), isRef(x),
/// sin, asin, sinh, cos, acos, cosh, tan, atan, tanh, ln, log2, log, sqrt, cbrt,
/// floor, ceil, round, pow, exp, rup, rdown, rhup, abs.
class JsInterpreter {
  final List<double?> lineValues; // 1-based accessed as index - 1
  final double Function(double) toRad;
  final double Function(double) fromRad;

  JsInterpreter({
    required this.lineValues,
    required this.toRad,
    required this.fromRad,
  });

  double? executeFunction({
    required String bodyCode,
    required List<String> paramNames,
    required List<JsArgValue> args,
  }) {
    String clean = bodyCode.trim();
    // If user pasted full `function name(...) { ... }`, extract the body inside braces.
    final fnMatch = RegExp(r'^function\s+[a-zA-Z_]\w*\s*\([^)]*\)\s*\{([\s\S]*)\}\s*$')
        .firstMatch(clean);
    if (fnMatch != null) {
      clean = fnMatch.group(1) ?? clean;
    }

    final tokens = _tokenize(clean);
    final parser = _JsParser(tokens);
    final stmts = parser.parseBlockBody();

    final env = <String, dynamic>{};
    for (int i = 0; i < paramNames.length; i++) {
      env[paramNames[i]] = i < args.length ? args[i] : const JsArgValue(numericValue: 0);
    }

    try {
      for (final s in stmts) {
        _execStmt(s, env);
      }
    } on _ReturnSignal catch (ret) {
      return _toDoubleOrNull(ret.value);
    }
    return null;
  }

  double? _toDoubleOrNull(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.isNaN || v.isInfinite ? null : v.toDouble();
    if (v is bool) return v ? 1.0 : 0.0;
    if (v is JsArgValue) return v.numericValue;
    if (v is String) return double.tryParse(v);
    return null;
  }

  double _asNum(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is bool) return v ? 1.0 : 0.0;
    if (v is JsArgValue) return v.numericValue ?? 0.0;
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }

  bool _asBool(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v != 0 && !v.isNaN;
    if (v is String) return v.isNotEmpty;
    if (v is JsArgValue) return (v.numericValue ?? 0) != 0;
    return true;
  }

  dynamic _execStmt(Map<String, dynamic> stmt, Map<String, dynamic> env) {
    switch (stmt['kind']) {
      case 'block':
        for (final s in (stmt['stmts'] as List<Map<String, dynamic>>)) {
          _execStmt(s, env);
        }
        return null;
      case 'var':
        final name = stmt['name'] as String;
        final init = stmt['init'] != null ? _evalExpr(stmt['init'], env) : null;
        env[name] = init;
        return null;
      case 'return':
        final v = stmt['expr'] != null ? _evalExpr(stmt['expr'], env) : null;
        throw _ReturnSignal(v);
      case 'break':
        throw _BreakSignal();
      case 'continue':
        throw _ContinueSignal();
      case 'if':
        if (_asBool(_evalExpr(stmt['cond'], env))) {
          _execStmt(stmt['then'] as Map<String, dynamic>, env);
        } else if (stmt['else'] != null) {
          _execStmt(stmt['else'] as Map<String, dynamic>, env);
        }
        return null;
      case 'while':
        int guard = 0;
        while (_asBool(_evalExpr(stmt['cond'], env))) {
          if (++guard > 10000) break;
          try {
            _execStmt(stmt['body'] as Map<String, dynamic>, env);
          } on _BreakSignal {
            break;
          } on _ContinueSignal {
            continue;
          }
        }
        return null;
      case 'for':
        if (stmt['init'] != null) {
          _execStmt(stmt['init'] as Map<String, dynamic>, env);
        }
        int guard = 0;
        while (stmt['cond'] == null || _asBool(_evalExpr(stmt['cond'], env))) {
          if (++guard > 10000) break;
          try {
            _execStmt(stmt['body'] as Map<String, dynamic>, env);
          } on _BreakSignal {
            break;
          } on _ContinueSignal {
            // proceed to update
          }
          if (stmt['update'] != null) {
            _evalExpr(stmt['update'], env);
          }
        }
        return null;
      case 'expr':
        return _evalExpr(stmt['expr'], env);
      default:
        return null;
    }
  }

  dynamic _evalExpr(Map<String, dynamic> expr, Map<String, dynamic> env) {
    switch (expr['kind']) {
      case 'num':
        return expr['val'] as double;
      case 'str':
        return expr['val'] as String;
      case 'bool':
        return expr['val'] as bool;
      case 'null':
        return null;
      case 'id':
        final name = expr['name'] as String;
        if (name == 'Math') return _MathMarker();
        if (name == 'PI' || name == 'π') return math.pi;
        return env[name];
      case 'array':
        return (expr['items'] as List)
            .map((e) => _evalExpr(e as Map<String, dynamic>, env))
            .toList();
      case 'index':
        final obj = _evalExpr(expr['obj'] as Map<String, dynamic>, env);
        final idx = _asNum(_evalExpr(expr['index'] as Map<String, dynamic>, env)).toInt();
        if (obj is List && idx >= 0 && idx < obj.length) return obj[idx];
        return null;
      case 'member':
        final obj = _evalExpr(expr['obj'] as Map<String, dynamic>, env);
        final prop = expr['prop'] as String;
        if (obj is List && prop == 'length') return obj.length.toDouble();
        if (obj is String && prop == 'length') return obj.length.toDouble();
        if (obj is _MathMarker) {
          if (prop == 'PI') return math.pi;
          if (prop == 'E') return math.e;
        }
        return null;
      case 'assign':
        final op = expr['op'] as String;
        final target = expr['target'] as Map<String, dynamic>;
        final rhs = _evalExpr(expr['value'] as Map<String, dynamic>, env);
        if (target['kind'] == 'id') {
          final name = target['name'] as String;
          if (op == '=') {
            env[name] = rhs;
            return rhs;
          }
          final cur = _asNum(env[name]);
          final r = _asNum(rhs);
          final next = switch (op) {
            '+=' => cur + r,
            '-=' => cur - r,
            '*=' => cur * r,
            '/=' => cur / r,
            '%=' => cur % r,
            _ => r,
          };
          env[name] = next;
          return next;
        } else if (target['kind'] == 'index') {
          final arr = _evalExpr(target['obj'] as Map<String, dynamic>, env);
          final idx = _asNum(_evalExpr(target['index'] as Map<String, dynamic>, env)).toInt();
          if (arr is List && idx >= 0 && idx < arr.length) {
            arr[idx] = rhs;
          }
          return rhs;
        }
        return rhs;
      case 'update':
        final name = expr['name'] as String;
        final isInc = expr['op'] == '++';
        final prefix = expr['prefix'] as bool;
        final cur = _asNum(env[name]);
        final next = isInc ? cur + 1.0 : cur - 1.0;
        env[name] = next;
        return prefix ? next : cur;
      case 'unary':
        final op = expr['op'] as String;
        final v = _evalExpr(expr['expr'] as Map<String, dynamic>, env);
        if (op == '-') return -_asNum(v);
        if (op == '+') return _asNum(v);
        if (op == '!') return !_asBool(v);
        return v;
      case 'ternary':
        return _asBool(_evalExpr(expr['cond'] as Map<String, dynamic>, env))
            ? _evalExpr(expr['then'] as Map<String, dynamic>, env)
            : _evalExpr(expr['else'] as Map<String, dynamic>, env);
      case 'binary':
        final op = expr['op'] as String;
        if (op == '&&') {
          final l = _evalExpr(expr['left'] as Map<String, dynamic>, env);
          return _asBool(l) ? _evalExpr(expr['right'] as Map<String, dynamic>, env) : l;
        }
        if (op == '||') {
          final l = _evalExpr(expr['left'] as Map<String, dynamic>, env);
          return _asBool(l) ? l : _evalExpr(expr['right'] as Map<String, dynamic>, env);
        }
        final l = _evalExpr(expr['left'] as Map<String, dynamic>, env);
        final r = _evalExpr(expr['right'] as Map<String, dynamic>, env);
        switch (op) {
          case '+':
            if (l is String || r is String) return '$l$r';
            return _asNum(l) + _asNum(r);
          case '-':
            return _asNum(l) - _asNum(r);
          case '*':
            return _asNum(l) * _asNum(r);
          case '/':
            return _asNum(l) / _asNum(r);
          case '%':
            return _asNum(l) % _asNum(r);
          case '==':
          case '===':
            return l == r || (l is num && r is num && l.toDouble() == r.toDouble());
          case '!=':
          case '!==':
            return !(l == r || (l is num && r is num && l.toDouble() == r.toDouble()));
          case '<':
            return _asNum(l) < _asNum(r);
          case '<=':
            return _asNum(l) <= _asNum(r);
          case '>':
            return _asNum(l) > _asNum(r);
          case '>=':
            return _asNum(l) >= _asNum(r);
        }
        return null;
      case 'call':
        return _evalCall(expr, env);
      case 'fn_expr':
        return expr;
    }
    return null;
  }

  dynamic _evalCall(Map<String, dynamic> expr, Map<String, dynamic> env) {
    final callee = expr['callee'] as Map<String, dynamic>;
    final rawArgs = (expr['args'] as List)
        .map((a) => _evalExpr(a as Map<String, dynamic>, env))
        .toList();

    if (callee['kind'] == 'member') {
      final obj = _evalExpr(callee['obj'] as Map<String, dynamic>, env);
      final method = callee['prop'] as String;
      if (obj is _MathMarker) {
        return _callBuiltin(method, rawArgs);
      }
      if (obj is List) {
        if (method == 'push' && rawArgs.isNotEmpty) {
          obj.add(rawArgs[0]);
          return obj.length.toDouble();
        }
        if (method == 'forEach' && rawArgs.isNotEmpty && rawArgs[0] is Map) {
          final cb = rawArgs[0] as Map<String, dynamic>;
          final params = cb['params'] as List<String>;
          final body = cb['body'] as List<Map<String, dynamic>>;
          for (int i = 0; i < obj.length; i++) {
            final childEnv = Map<String, dynamic>.from(env);
            if (params.isNotEmpty) childEnv[params[0]] = obj[i];
            if (params.length > 1) childEnv[params[1]] = i.toDouble();
            try {
              for (final s in body) {
                _execStmt(s, childEnv);
              }
            } on _ReturnSignal {
              // ignore return inside forEach callback
            }
            // Propagate mutated outer vars
            for (final k in env.keys) {
              if (!params.contains(k) && childEnv.containsKey(k)) {
                env[k] = childEnv[k];
              }
            }
          }
          return null;
        }
      }
      return null;
    }

    if (callee['kind'] == 'id') {
      final name = callee['name'] as String;
      return _callBuiltin(name, rawArgs);
    }
    return null;
  }

  dynamic _callBuiltin(String name, List<dynamic> args) {
    double a0() => args.isNotEmpty ? _asNum(args[0]) : 0.0;
    double a1() => args.length > 1 ? _asNum(args[1]) : 0.0;

    switch (name) {
      case 'val':
        if (args.isEmpty) return 0.0;
        return _asNum(args[0]);
      case 'isRef':
        if (args.isEmpty) return false;
        return args[0] is JsArgValue && (args[0] as JsArgValue).isLineRef;
      case 'vals':
        if (args.length < 2) return <String>[];
        final p1 = args[0];
        final p2 = args[1];
        if (p1 is JsArgValue &&
            p2 is JsArgValue &&
            p1.lineRefNumber != null &&
            p2.lineRefNumber != null) {
          final start = math.min(p1.lineRefNumber!, p2.lineRefNumber!);
          final end = math.max(p1.lineRefNumber!, p2.lineRefNumber!);
          final out = <String>[];
          for (int line = start; line <= end; line++) {
            final idx = line - 1;
            if (idx >= 0 && idx < lineValues.length && lineValues[idx] != null) {
              out.add(lineValues[idx]!.toString());
            }
          }
          return out;
        }
        return <String>[];
      case 'parseInt':
        if (args.isEmpty) return 0.0;
        if (args[0] is num) return (args[0] as num).truncateToDouble();
        return (int.tryParse(args[0].toString().trim()) ??
                double.tryParse(args[0].toString().trim())?.truncate() ??
                0)
            .toDouble();
      case 'parseFloat':
      case 'Number':
        return a0();
      case 'sin':
        return math.sin(toRad(a0()));
      case 'asin':
        return fromRad(math.asin(a0()));
      case 'sinh':
        final x = a0();
        return (math.exp(x) - math.exp(-x)) / 2.0;
      case 'cos':
        return math.cos(toRad(a0()));
      case 'acos':
        return fromRad(math.acos(a0()));
      case 'cosh':
        final x = a0();
        return (math.exp(x) + math.exp(-x)) / 2.0;
      case 'tan':
        return math.tan(toRad(a0()));
      case 'atan':
        return fromRad(math.atan(a0()));
      case 'tanh':
        final x = a0();
        final ep = math.exp(x);
        final en = math.exp(-x);
        return (ep - en) / (ep + en);
      case 'ln':
        return math.log(a0());
      case 'log2':
        return math.log(a0()) / math.ln2;
      case 'log':
      case 'log10':
        return math.log(a0()) / math.ln10;
      case 'sqrt':
        return math.sqrt(a0());
      case 'cbrt':
        final x = a0();
        return x < 0 ? -math.pow(-x, 1.0 / 3.0).toDouble() : math.pow(x, 1.0 / 3.0).toDouble();
      case 'floor':
        return a0().floorToDouble();
      case 'ceil':
        return a0().ceilToDouble();
      case 'round':
        return a0().roundToDouble();
      case 'pow':
        return math.pow(a0(), a1()).toDouble();
      case 'exp':
        return math.exp(a0());
      case 'abs':
        return a0().abs();
      case 'max':
        return args.map(_asNum).reduce(math.max);
      case 'min':
        return args.map(_asNum).reduce(math.min);
      case 'rup':
        return _roundPlaces(a0(), a1().toInt(), mode: 'up');
      case 'rdown':
        return _roundPlaces(a0(), a1().toInt(), mode: 'down');
      case 'rhup':
        return _roundPlaces(a0(), a1().toInt(), mode: 'halfUp');
    }
    return 0.0;
  }

  double _roundPlaces(double val, int places, {required String mode}) {
    final factor = math.pow(10.0, places).toDouble();
    final scaled = val * factor;
    final r = switch (mode) {
      'up' => scaled.ceilToDouble(),
      'down' => scaled.floorToDouble(),
      _ => scaled >= 0 ? (scaled + 0.5).floorToDouble() : (scaled - 0.5).ceilToDouble(),
    };
    return r / factor;
  }

  List<_Tok> _tokenize(String src) {
    final out = <_Tok>[];
    int i = 0;
    while (i < src.length) {
      final ch = src[i];
      if (ch.trim().isEmpty) {
        i++;
        continue;
      }
      if (ch == '/' && i + 1 < src.length && src[i + 1] == '/') {
        while (i < src.length && src[i] != '\n') {
          i++;
        }
        continue;
      }
      if (ch == '/' && i + 1 < src.length && src[i + 1] == '*') {
        i += 2;
        while (i + 1 < src.length && !(src[i] == '*' && src[i + 1] == '/')) {
          i++;
        }
        i += 2;
        continue;
      }
      if (ch == '\'' || ch == '"') {
        final q = ch;
        i++;
        final sb = StringBuffer();
        while (i < src.length && src[i] != q) {
          if (src[i] == '\\' && i + 1 < src.length) {
            i++;
          }
          sb.write(src[i++]);
        }
        i++;
        out.add(_Tok('str', sb.toString()));
        continue;
      }
      if (RegExp(r'[0-9]').hasMatch(ch) ||
          (ch == '.' && i + 1 < src.length && RegExp(r'[0-9]').hasMatch(src[i + 1]))) {
        final start = i;
        while (i < src.length && RegExp(r'[0-9.]').hasMatch(src[i])) {
          i++;
        }
        out.add(_Tok('num', src.substring(start, i)));
        continue;
      }
      if (RegExp(r'[a-zA-Z_$]').hasMatch(ch)) {
        final start = i;
        while (i < src.length && RegExp(r'[a-zA-Z0-9_$]').hasMatch(src[i])) {
          i++;
        }
        out.add(_Tok('id', src.substring(start, i)));
        continue;
      }
      final three = i + 3 <= src.length ? src.substring(i, i + 3) : '';
      if (three == '===' || three == '!==') {
        out.add(_Tok('sym', three));
        i += 3;
        continue;
      }
      final two = i + 2 <= src.length ? src.substring(i, i + 2) : '';
      if (['==', '!=', '<=', '>=', '&&', '||', '++', '--', '+=', '-=', '*=', '/=', '%='].contains(two)) {
        out.add(_Tok('sym', two));
        i += 2;
        continue;
      }
      out.add(_Tok('sym', ch));
      i++;
    }
    return out;
  }
}

class _MathMarker {}

class _Tok {
  final String type;
  final String text;
  _Tok(this.type, this.text);
}

class _JsParser {
  final List<_Tok> tokens;
  int pos = 0;

  _JsParser(this.tokens);

  bool get isAtEnd => pos >= tokens.length;
  _Tok? get peek => isAtEnd ? null : tokens[pos];
  bool match(String text) {
    if (!isAtEnd && tokens[pos].text == text) {
      pos++;
      return true;
    }
    return false;
  }

  List<Map<String, dynamic>> parseBlockBody() {
    final stmts = <Map<String, dynamic>>[];
    while (!isAtEnd && peek?.text != '}') {
      stmts.add(parseStmt());
    }
    return stmts;
  }

  Map<String, dynamic> parseStmt() {
    if (match('{')) {
      final stmts = parseBlockBody();
      match('}');
      return {'kind': 'block', 'stmts': stmts};
    }
    if (match('var') || match('let') || match('const')) {
      final name = tokens[pos++].text;
      Map<String, dynamic>? init;
      if (match('=')) init = parseExpr();
      match(';');
      return {'kind': 'var', 'name': name, 'init': init};
    }
    if (match('return')) {
      Map<String, dynamic>? expr;
      if (!isAtEnd && peek?.text != ';' && peek?.text != '}') {
        expr = parseExpr();
      }
      match(';');
      return {'kind': 'return', 'expr': expr};
    }
    if (match('break')) {
      match(';');
      return {'kind': 'break'};
    }
    if (match('continue')) {
      match(';');
      return {'kind': 'continue'};
    }
    if (match('if')) {
      match('(');
      final cond = parseExpr();
      match(')');
      final thenStmt = parseStmt();
      Map<String, dynamic>? elseStmt;
      if (match('else')) elseStmt = parseStmt();
      return {'kind': 'if', 'cond': cond, 'then': thenStmt, 'else': elseStmt};
    }
    if (match('while')) {
      match('(');
      final cond = parseExpr();
      match(')');
      final body = parseStmt();
      return {'kind': 'while', 'cond': cond, 'body': body};
    }
    if (match('for')) {
      match('(');
      Map<String, dynamic>? init;
      if (!match(';')) {
        init = parseStmt();
      }
      Map<String, dynamic>? cond;
      if (!match(';')) {
        cond = parseExpr();
        match(';');
      }
      Map<String, dynamic>? update;
      if (!match(')')) {
        update = parseExpr();
        match(')');
      }
      final body = parseStmt();
      return {'kind': 'for', 'init': init, 'cond': cond, 'update': update, 'body': body};
    }
    final e = parseExpr();
    match(';');
    return {'kind': 'expr', 'expr': e};
  }

  Map<String, dynamic> parseExpr() => parseAssign();

  Map<String, dynamic> parseAssign() {
    final left = parseTernary();
    if (!isAtEnd && ['=', '+=', '-=', '*=', '/=', '%='].contains(peek?.text)) {
      final op = tokens[pos++].text;
      final right = parseAssign();
      return {'kind': 'assign', 'op': op, 'target': left, 'value': right};
    }
    return left;
  }

  Map<String, dynamic> parseTernary() {
    final cond = parseOr();
    if (match('?')) {
      final t = parseExpr();
      match(':');
      final f = parseExpr();
      return {'kind': 'ternary', 'cond': cond, 'then': t, 'else': f};
    }
    return cond;
  }

  Map<String, dynamic> parseOr() {
    var left = parseAnd();
    while (match('||')) {
      left = {'kind': 'binary', 'op': '||', 'left': left, 'right': parseAnd()};
    }
    return left;
  }

  Map<String, dynamic> parseAnd() {
    var left = parseEq();
    while (match('&&')) {
      left = {'kind': 'binary', 'op': '&&', 'left': left, 'right': parseEq()};
    }
    return left;
  }

  Map<String, dynamic> parseEq() {
    var left = parseRel();
    while (!isAtEnd && ['==', '===', '!=', '!=='].contains(peek?.text)) {
      final op = tokens[pos++].text;
      left = {'kind': 'binary', 'op': op, 'left': left, 'right': parseRel()};
    }
    return left;
  }

  Map<String, dynamic> parseRel() {
    var left = parseAdd();
    while (!isAtEnd && ['<', '<=', '>', '>='].contains(peek?.text)) {
      final op = tokens[pos++].text;
      left = {'kind': 'binary', 'op': op, 'left': left, 'right': parseAdd()};
    }
    return left;
  }

  Map<String, dynamic> parseAdd() {
    var left = parseMul();
    while (!isAtEnd && (peek?.text == '+' || peek?.text == '-')) {
      final op = tokens[pos++].text;
      left = {'kind': 'binary', 'op': op, 'left': left, 'right': parseMul()};
    }
    return left;
  }

  Map<String, dynamic> parseMul() {
    var left = parseUnary();
    while (!isAtEnd && (peek?.text == '*' || peek?.text == '/' || peek?.text == '%')) {
      final op = tokens[pos++].text;
      left = {'kind': 'binary', 'op': op, 'left': left, 'right': parseUnary()};
    }
    return left;
  }

  Map<String, dynamic> parseUnary() {
    if (!isAtEnd && (peek?.text == '++' || peek?.text == '--')) {
      final op = tokens[pos++].text;
      final name = tokens[pos++].text;
      return {'kind': 'update', 'op': op, 'name': name, 'prefix': true};
    }
    if (!isAtEnd && (peek?.text == '-' || peek?.text == '+' || peek?.text == '!')) {
      final op = tokens[pos++].text;
      return {'kind': 'unary', 'op': op, 'expr': parseUnary()};
    }
    return parsePostfix();
  }

  Map<String, dynamic> parsePostfix() {
    var expr = parsePrimary();
    while (!isAtEnd) {
      if (match('(')) {
        final args = <Map<String, dynamic>>[];
        if (!match(')')) {
          do {
            args.add(parseExpr());
          } while (match(','));
          match(')');
        }
        expr = {'kind': 'call', 'callee': expr, 'args': args};
      } else if (match('.')) {
        final prop = tokens[pos++].text;
        expr = {'kind': 'member', 'obj': expr, 'prop': prop};
      } else if (match('[')) {
        final idx = parseExpr();
        match(']');
        expr = {'kind': 'index', 'obj': expr, 'index': idx};
      } else if (expr['kind'] == 'id' && (peek?.text == '++' || peek?.text == '--')) {
        final op = tokens[pos++].text;
        expr = {'kind': 'update', 'op': op, 'name': expr['name'], 'prefix': false};
      } else {
        break;
      }
    }
    return expr;
  }

  Map<String, dynamic> parsePrimary() {
    if (isAtEnd) return {'kind': 'null'};
    if (match('function')) {
      if (peek?.type == 'id') pos++;
      match('(');
      final params = <String>[];
      if (!match(')')) {
        do {
          if (!isAtEnd) params.add(tokens[pos++].text);
        } while (match(','));
        match(')');
      }
      match('{');
      final body = parseBlockBody();
      match('}');
      return {'kind': 'fn_expr', 'params': params, 'body': body};
    }
    if (match('(')) {
      final e = parseExpr();
      match(')');
      return e;
    }
    if (match('[')) {
      final items = <Map<String, dynamic>>[];
      if (!match(']')) {
        do {
          items.add(parseExpr());
        } while (match(','));
        match(']');
      }
      return {'kind': 'array', 'items': items};
    }
    final t = tokens[pos++];
    if (t.type == 'num') return {'kind': 'num', 'val': double.tryParse(t.text) ?? 0.0};
    if (t.type == 'str') return {'kind': 'str', 'val': t.text};
    if (t.text == 'true') return {'kind': 'bool', 'val': true};
    if (t.text == 'false') return {'kind': 'bool', 'val': false};
    if (t.text == 'null' || t.text == 'undefined') return {'kind': 'null'};
    return {'kind': 'id', 'name': t.text};
  }
}
