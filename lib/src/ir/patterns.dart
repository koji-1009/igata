/// Patterns (`pattern`, `patternProperties`, `propertyNames`) as JSON Schema
/// reads them: ECMA-262 regular expressions with the `u` flag, which match a
/// string where they match anywhere in it.
library;

import 'dart:collection';

/// Whether every string matches [pattern] (kanagata's `matchesAll` of any
/// text). `false` where [matchSets] cannot tell.
bool matchesEveryString(String pattern) => _everyString[pattern] ??=
    matchSets([pattern])?.every((s) => s.isNotEmpty) ?? false;

/// What [matchesEveryString] read of each pattern: a document repeats them.
final Map<String, bool> _everyString = {};

/// The sets of [patterns], by index, that a string matches each of and no
/// other of: `{}` where a string matches none of them. `null` where that
/// cannot be told: a pattern Dart cannot read, one with a lookaround, a word
/// boundary, a back reference, a property escape or a `^` / `$` that does not
/// end one of its alternatives, or patterns too large to read.
Set<Set<int>>? matchSets(List<String> patterns) {
  final read = [for (final pattern in patterns) _read(pattern)];
  if (read.contains(null)) return null;
  try {
    final machine = _Machine();
    final starts = <int>[];
    final accepts = <int>[];
    for (final re in read) {
      final start = machine.state();
      starts.add(start);
      accepts.add(machine.build(re!, start));
    }
    return machine.matchSets(starts, accepts);
  } on _Unread {
    return null;
  }
}

/// The strings [pattern] matches where it is fixed text anchored at both
/// ends, in the order of its alternatives: characters (a class or escape of
/// one character among them), groups and `|`, each alternative between `^`
/// and `$`. `null` for any other pattern, and one [matchSets] does not read.
List<String>? fixedTexts(String pattern) => switch (_read(pattern)) {
  final re? => _texts(re)?.toSet().toList(),
  null => null,
};

/// [pattern] read; `null` where Dart cannot read it, or it has what no
/// machine here says.
_Re? _read(String pattern) {
  try {
    RegExp(pattern, unicode: true);
    return _Parser(pattern).alternatives(top: true);
  } on FormatException {
    return null;
  } on _Unread {
    return null;
  }
}

/// The strings [re] matches where they are fixed texts: no repetition, and
/// one character each of its letters; `null` otherwise.
List<String>? _texts(_Re re) {
  switch (re) {
    case _Letters(:final chars):
      final count = chars.fold(0, (n, r) => n + r.$2 - r.$1 + 1);
      return count == 1 ? [String.fromCharCode(chars.single.$1)] : null;
    case _Seq(:final items):
      var texts = [''];
      for (final item in items) {
        final next = _texts(item);
        if (next == null) return null;
        texts = [
          for (final a in texts)
            for (final b in next) '$a$b',
        ];
      }
      return texts;
    case _Alt(:final alternatives):
      final texts = <String>[];
      for (final alternative in alternatives) {
        final next = _texts(alternative);
        if (next == null) return null;
        texts.addAll(next);
      }
      return texts;
    case _Rep():
      return null;
  }
}

/// What no machine says, or more than one is built of: a reason to stop
/// reading.
final class _Unread implements Exception {
  const _Unread();
}

/// Characters: code point ranges, from and to, in order and apart.
typedef _Chars = List<(int, int)>;

const _last = 0x10FFFF;

_Chars _either(Iterable<(int, int)> ranges) {
  final sorted = [...ranges]..sort((x, y) => x.$1.compareTo(y.$1));
  final out = <(int, int)>[];
  for (final (from, to) in sorted) {
    if (out.isNotEmpty && from <= out.last.$2 + 1) {
      final (f, t) = out.last;
      out.last = (f, to > t ? to : t);
    } else {
      out.add((from, to));
    }
  }
  return out;
}

_Chars _other(_Chars set) {
  final out = <(int, int)>[];
  var next = 0;
  for (final (from, to) in set) {
    if (from > next) out.add((next, from - 1));
    next = to + 1;
  }
  if (next <= _last) out.add((next, _last));
  return out;
}

bool _has(_Chars set, int c) {
  for (final (from, to) in set) {
    if (c < from) return false;
    if (c <= to) return true;
  }
  return false;
}

/// What `\s` matches: WhiteSpace and LineTerminator (ECMA-262).
final _Chars _space = _either(const [
  (0x09, 0x0D),
  (0x20, 0x20),
  (0xA0, 0xA0),
  (0x1680, 0x1680),
  (0x2000, 0x200A),
  (0x2028, 0x2029),
  (0x202F, 0x202F),
  (0x205F, 0x205F),
  (0x3000, 0x3000),
  (0xFEFF, 0xFEFF),
]);

const _Chars _digit = [(0x30, 0x39)];

const _Chars _word = [(0x30, 0x39), (0x41, 0x5A), (0x5F, 0x5F), (0x61, 0x7A)];

/// What `.` matches: every character but a line terminator (LF, CR, LS,
/// PS).
final _Chars _dot = _other(const [
  (0x0A, 0x0A),
  (0x0D, 0x0D),
  (0x2028, 0x2029),
]);

/// What a class escape matches: `\d`, `\s`, `\w`, or everything but one of
/// those (`\D`); `null` for any other escape.
_Chars? _classEscape(String c) => switch (c) {
  'd' => _digit,
  's' => _space,
  'w' => _word,
  'D' => _other(_digit),
  'S' => _other(_space),
  'W' => _other(_word),
  _ => null,
};

/// A pattern read: characters, a sequence, alternatives, a repetition.
sealed class _Re {
  const _Re();
}

final class _Letters extends _Re {
  const _Letters(this.chars);
  final _Chars chars;
}

final class _Seq extends _Re {
  const _Seq(this.items);
  final List<_Re> items;
}

final class _Alt extends _Re {
  const _Alt(this.alternatives);
  final List<_Re> alternatives;
}

final class _Rep extends _Re {
  const _Rep(this.item, this.min, this.max);
  final _Re item;
  final int min;

  /// `null` for no end.
  final int? max;
}

/// Any text: what is around a pattern where `^` / `$` do not anchor it.
const _Re _anyText = _Rep(_Letters([(0, _last)]), 0, null);

/// A reader of a pattern's code points, one RegExp reads with the `u` flag
/// (so it does not end where a part of it is due). Lookarounds, word
/// boundaries, back references and property escapes, which no machine here
/// says, throw [_Unread].
final class _Parser {
  _Parser(String pattern)
    : _cs = [for (final r in pattern.runes) String.fromCharCode(r)];

  final List<String> _cs;
  var _i = 0;

  bool get _done => _i >= _cs.length;

  String? _peek([int ahead = 0]) =>
      _i + ahead < _cs.length ? _cs[_i + ahead] : null;

  String _next() => _cs[_i++];

  /// alternation := sequence ('|' sequence)*
  _Re alternatives({required bool top}) {
    final alternatives = [_items(top: top)];
    while (_peek() == '|') {
      _i++;
      alternatives.add(_items(top: top));
    }
    return alternatives.length == 1 ? alternatives.single : _Alt(alternatives);
  }

  /// A sequence of terms; at the top `^` and `$` anchor it, and any text is
  /// around it without them.
  _Re _items({required bool top}) {
    final items = <_Re>[];
    if (top && _peek() == '^') {
      _i++;
    } else if (top) {
      items.add(_anyText);
    }
    var end = false;
    while (!_done && _peek() != '|' && _peek() != ')') {
      if (top && _peek() == r'$') {
        _i++;
        end = true;
        break;
      }
      items.add(_term());
    }
    // A `$` before the sequence ends anchors what no machine here says.
    if (end && !_done && _peek() != '|') throw const _Unread();
    if (top && !end) items.add(_anyText);
    return _Seq(items);
  }

  /// term := atom quantifier?
  _Re _term() {
    final atom = _atom();
    final int min;
    final int? max;
    switch (_peek()) {
      case '?':
        (min, max) = (0, 1);
      case '+':
        (min, max) = (1, null);
      case '*':
        (min, max) = (0, null);
      case '{':
        // With the `u` flag a `{` here begins a quantifier.
        final match = RegExp(
          r'^\{(\d+)(,(\d*))?\}',
        ).firstMatch(_cs.sublist(_i).join())!;
        _i += match[0]!.length - 1;
        min = int.tryParse(match[1]!) ?? (throw const _Unread());
        max = match[2] == null
            ? min
            : match[3]!.isEmpty
            ? null
            : int.tryParse(match[3]!) ?? (throw const _Unread());
      default:
        return atom;
    }
    _i++;
    // A `?` after a quantifier makes it lazy, which changes no match.
    if (_peek() == '?') _i++;
    return _Rep(atom, min, max);
  }

  _Re _atom() {
    final c = _next();
    switch (c) {
      case '(':
        if (_peek() == '?') {
          _i++;
          final kind = _next();
          // (?:…) and (?<name>…) group; lookarounds and modifiers say what
          // no machine here does.
          if (kind == '<' && _peek() != '=' && _peek() != '!') {
            while (_next() != '>') {}
          } else if (kind != ':') {
            throw const _Unread();
          }
        }
        final re = alternatives(top: false);
        _next(); // ')'
        return re;
      case '[':
        return _Letters(_class());
      case r'\':
        return _Letters(_escape(inClass: false).chars);
      // `^` and `$` here anchor what no machine here says.
      case '^' || r'$':
        throw const _Unread();
      case '.':
        return _Letters(_dot);
      default:
        final code = c.runes.single;
        return _Letters([(code, code)]);
    }
  }

  /// What an escape matches, and the character it is where it is one. In a
  /// class `\b` is a backspace and `\-` a hyphen; outside it `\b` and `\B`
  /// are word boundaries.
  ({int? char, _Chars chars}) _escape({required bool inClass}) {
    final c = _next();
    final int? code;
    if (r'^$\.*+?()[]{}|/'.contains(c) || (inClass && c == '-')) {
      code = c.runes.single;
    } else {
      code = switch (c) {
        't' => 0x09,
        'n' => 0x0A,
        'v' => 0x0B,
        'f' => 0x0C,
        'r' => 0x0D,
        // With the `u` flag `\0` is not followed by a digit.
        '0' => 0x00,
        'b' when inClass => 0x08,
        'c' => _next().runes.single % 32,
        'x' => _hex(2),
        'u' => _unicode(),
        _ => null,
      };
    }
    if (code != null) return (char: code, chars: [(code, code)]);
    // Word boundaries, back references, `\k<name>`, `\p{…}`.
    final chars = _classEscape(c) ?? (throw const _Unread());
    return (char: null, chars: chars);
  }

  int _hex(int n) {
    final digits = _cs.sublist(_i, _i + n).join();
    _i += n;
    return int.parse(digits, radix: 16);
  }

  /// The character of a `\u` escape: `\u{…}`, or `\uXXXX`, two of which
  /// that are a surrogate pair are one character with the `u` flag.
  int _unicode() {
    if (_peek() == '{') {
      _i++;
      final digits = StringBuffer();
      for (var d = _next(); d != '}'; d = _next()) {
        digits.write(d);
      }
      return int.parse(digits.toString(), radix: 16);
    }
    final unit = _hex(4);
    if (unit >= 0xD800 &&
        unit <= 0xDBFF &&
        _i + 6 <= _cs.length &&
        _cs[_i] == r'\' &&
        _cs[_i + 1] == 'u') {
      final low = int.tryParse(_cs.sublist(_i + 2, _i + 6).join(), radix: 16);
      if (low != null && low >= 0xDC00 && low <= 0xDFFF) {
        _i += 6;
        return 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00);
      }
    }
    return unit;
  }

  /// `[…]`: the characters it matches.
  _Chars _class() {
    final negated = _peek() == '^';
    if (negated) _i++;
    final ranges = <(int, int)>[];
    ({int? char, _Chars chars}) one() {
      final c = _next();
      if (c == r'\') return _escape(inClass: true);
      final code = c.runes.single;
      return (char: code, chars: [(code, code)]);
    }

    while (_peek() != ']') {
      final from = one();
      if (from.char != null && _peek() == '-' && _peek(1) != ']') {
        _i++;
        // With the `u` flag a range ends at a character, not a class
        // escape.
        final to = one().char ?? (throw const _Unread());
        ranges.add((from.char!, to));
      } else {
        ranges.addAll(from.chars);
      }
    }
    _i++;
    final chars = _either(ranges);
    return negated ? _other(chars) : chars;
  }
}

/// The most states a machine has before the reading stops.
const _maxStates = 5000;

/// The most sets of states [_Machine.acceptsEveryString] visits before it
/// stops.
const _maxSets = 10000;

/// A nondeterministic machine over characters: each state's moves, and its
/// free moves.
final class _Machine {
  final List<List<(_Chars, int)>> _moves = [];
  final List<List<int>> _free = [];

  int state() {
    if (_moves.length >= _maxStates) throw const _Unread();
    _moves.add([]);
    _free.add([]);
    return _moves.length - 1;
  }

  /// The states of [re]'s strings, from [from] to the one returned.
  int build(_Re re, int from) {
    switch (re) {
      case _Letters(:final chars):
        final to = state();
        _moves[from].add((chars, to));
        return to;
      case _Seq(:final items):
        var at = from;
        for (final item in items) {
          at = build(item, at);
        }
        return at;
      case _Alt(:final alternatives):
        final to = state();
        for (final r in alternatives) {
          final start = state();
          _free[from].add(start);
          _free[build(r, start)].add(to);
        }
        return to;
      case _Rep(:final item, :final min, :final max):
        var at = from;
        for (var k = 0; k < min; k++) {
          at = build(item, at);
        }
        if (max == null) {
          final start = state();
          _free[at].add(start);
          _free[build(item, start)].add(start);
          return start;
        }
        final to = state();
        for (var k = min; k < max; k++) {
          _free[at].add(to);
          at = build(item, at);
        }
        _free[at].add(to);
        return to;
    }
  }

  /// The states reachable from [states] by free moves, in order.
  List<int> _closure(Iterable<int> states) {
    final seen = {...states};
    final todo = [...seen];
    while (todo.isNotEmpty) {
      final s = todo.removeLast();
      for (final t in _free[s]) {
        if (seen.add(t)) todo.add(t);
      }
    }
    return seen.toList()..sort();
  }

  List<int> _step(List<int> states, int c) => _closure([
    for (final s in states)
      for (final (chars, to) in _moves[s])
        if (_has(chars, c)) to,
  ]);

  /// The sets of the machines from [starts] to [accepts], by index, that a
  /// string takes to their ends and no other; `null` past [_maxSets] sets of
  /// states.
  Set<Set<int>>? matchSets(List<int> starts, List<int> accepts) {
    // The characters no move tells apart are one: each range between the
    // bounds of any move.
    final bounds = <int>{0};
    for (final moves in _moves) {
      for (final (chars, _) in moves) {
        for (final (from, to) in chars) {
          bounds.add(from);
          if (to < _last) bounds.add(to + 1);
        }
      }
    }
    final out = LinkedHashSet<Set<int>>(
      equals: (x, y) => x.length == y.length && x.containsAll(y),
      hashCode: Object.hashAllUnordered,
    );
    final first = _closure(starts);
    final seen = {first.join(',')};
    final todo = [first];
    while (todo.isNotEmpty) {
      final states = todo.removeLast();
      out.add({
        for (final (i, accept) in accepts.indexed)
          if (states.contains(accept)) i,
      });
      for (final c in bounds) {
        final next = _step(states, c);
        if (seen.add(next.join(','))) {
          if (seen.length > _maxSets) return null;
          todo.add(next);
        }
      }
    }
    return out;
  }
}
