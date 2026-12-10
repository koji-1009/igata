import 'exact_number.dart';

/// A JSON syntax error at a line and column (both from 1).
final class JsonSyntaxError implements Exception {
  /// Creates the error.
  const JsonSyntaxError(this.line, this.column, this.message);

  /// The line, from 1.
  final int line;

  /// The column, from 1, counting characters (a surrogate pair is one).
  final int column;

  /// What is wrong.
  final String message;
}

/// Parses a JSON document: objects as insertion-ordered maps, arrays as
/// lists, numbers as `int` (an integer literal within 64 bits), `double`, or
/// [ExactNumber] (one a `double` does not hold).
/// A key repeated in one object is an error, since a schema with two is
/// ambiguous. Throws [JsonSyntaxError].
Object? parseJson(String source) {
  final parser = _Parser(source);
  parser.ws();
  final value = parser.value();
  parser.ws();
  if (parser.pos < source.length) {
    throw parser.err('unexpected characters after the JSON value');
  }
  return value;
}

final class _Parser {
  _Parser(this.src);

  final String src;
  int pos = 0;

  JsonSyntaxError err(String message, [int? at]) {
    var line = 1;
    var column = 1;
    final end = at ?? pos;
    for (var i = 0; i < end; i++) {
      final c = src.codeUnitAt(i);
      if (c == 0x0a) {
        line++;
        column = 1;
      } else if (c < 0xdc00 || c > 0xdfff) {
        // A low surrogate continues the character its high surrogate began.
        column++;
      }
    }
    return JsonSyntaxError(line, column, message);
  }

  int peek() => pos < src.length ? src.codeUnitAt(pos) : -1;

  void ws() {
    while (pos < src.length) {
      final c = src.codeUnitAt(pos);
      if (c != 0x20 && c != 0x09 && c != 0x0a && c != 0x0d) return;
      pos++;
    }
  }

  JsonSyntaxError unexpected() {
    if (pos >= src.length) return err('unexpected end of input');
    final rune = String.fromCharCodes(src.runes.skip(_runeIndex(pos)).take(1));
    return err('unexpected character ${_quote(rune)}');
  }

  int _runeIndex(int codeUnitIndex) {
    var runes = 0;
    for (var i = 0; i < codeUnitIndex; i++) {
      final c = src.codeUnitAt(i);
      if (c < 0xdc00 || c > 0xdfff) runes++;
    }
    return runes;
  }

  Object? value() {
    switch (peek()) {
      case 0x7b: // {
        return object();
      case 0x5b: // [
        return array();
      case 0x22: // "
        return string();
      case 0x74: // t
        return literal('true', true);
      case 0x66: // f
        return literal('false', false);
      case 0x6e: // n
        return literal('null', null);
      default:
        final c = peek();
        if (c == 0x2d || (c >= 0x30 && c <= 0x39)) return number();
        throw unexpected();
    }
  }

  Map<String, Object?> object() {
    pos++;
    final members = <String, Object?>{};
    ws();
    if (peek() == 0x7d) {
      pos++;
      return members;
    }
    for (;;) {
      ws();
      final c = peek();
      if (c != 0x22) {
        // An empty object returned above, so `}` here follows a comma.
        if (c == 0x7d) throw err('trailing comma');
        throw unexpected();
      }
      final keyStart = pos;
      final key = string();
      if (members.containsKey(key)) {
        throw err('duplicate key ${_quote(key)}', keyStart);
      }
      ws();
      if (peek() != 0x3a) {
        throw err(
          pos >= src.length ? 'unexpected end of input' : "expected ':'",
        );
      }
      pos++;
      ws();
      members[key] = value();
      ws();
      final d = peek();
      if (d == 0x2c) {
        pos++;
      } else if (d == 0x7d) {
        pos++;
        return members;
      } else {
        throw err(
          pos >= src.length ? 'unexpected end of input' : "expected ',' or '}'",
        );
      }
    }
  }

  List<Object?> array() {
    pos++;
    final items = <Object?>[];
    ws();
    if (peek() == 0x5d) {
      pos++;
      return items;
    }
    for (;;) {
      ws();
      if (peek() == 0x5d) throw err('trailing comma');
      items.add(value());
      ws();
      final d = peek();
      if (d == 0x2c) {
        pos++;
      } else if (d == 0x5d) {
        pos++;
        return items;
      } else {
        throw err(
          pos >= src.length ? 'unexpected end of input' : "expected ',' or ']'",
        );
      }
    }
  }

  String string() {
    pos++; // opening quote
    StringBuffer? out;
    var runStart = pos;
    for (;;) {
      if (pos >= src.length) throw err('unexpected end of input in string');
      final c = src.codeUnitAt(pos);
      if (c == 0x22) {
        final tail = src.substring(runStart, pos);
        pos++;
        if (out == null) return tail;
        out.write(tail);
        return out.toString();
      }
      if (c == 0x5c) {
        out ??= StringBuffer();
        out.write(src.substring(runStart, pos));
        out.write(escape());
        runStart = pos;
        continue;
      }
      if (c < 0x20) throw err('control character in string');
      pos++;
    }
  }

  String escape() {
    final start = pos;
    pos++; // backslash
    final c = peek();
    String out;
    switch (c) {
      case 0x22:
        out = '"';
      case 0x5c:
        out = r'\';
      case 0x2f:
        out = '/';
      case 0x62:
        out = '\b';
      case 0x66:
        out = '\f';
      case 0x6e:
        out = '\n';
      case 0x72:
        out = '\r';
      case 0x74:
        out = '\t';
      case 0x75:
        // A UTF-16 code unit; a surrogate pair is two escapes, joined in the string.
        final end = pos + 5 <= src.length ? pos + 5 : src.length;
        final hex = src.substring(pos + 1, end);
        if (hex.length < 4 || !_hex4.hasMatch(hex)) {
          // Input that ends within the digits ends within the string.
          if (_hexOnly.hasMatch(hex) && end == src.length) {
            pos = src.length;
            throw err('unexpected end of input in string');
          }
          throw err('invalid escape sequence', start);
        }
        pos += 5;
        return String.fromCharCode(int.parse(hex, radix: 16));
      default:
        if (pos >= src.length) throw err('unexpected end of input in string');
        throw err('invalid escape sequence', start);
    }
    pos++;
    return out;
  }

  Object number() {
    final start = pos;
    var integral = true;
    if (peek() == 0x2d) pos++;
    final first = peek();
    if (first == 0x30) {
      pos++;
    } else if (first >= 0x31 && first <= 0x39) {
      digits();
    } else {
      throw err('invalid number', start);
    }
    if (peek() == 0x2e) {
      integral = false;
      pos++;
      if (!_isDigit(peek())) throw err('invalid number', start);
      digits();
    }
    final e = peek();
    if (e == 0x65 || e == 0x45) {
      integral = false;
      pos++;
      final sign = peek();
      if (sign == 0x2b || sign == 0x2d) pos++;
      if (!_isDigit(peek())) throw err('invalid number', start);
      digits();
    }
    final text = src.substring(start, pos);
    if (integral) {
      final i = int.tryParse(text);
      if (i != null) return i;
    }
    return numberOf(text, double.parse(text));
  }

  void digits() {
    while (_isDigit(peek())) {
      pos++;
    }
  }

  Object? literal(String word, Object? v) {
    if (!src.startsWith(word, pos)) throw unexpected();
    pos += word.length;
    return v;
  }
}

final _hex4 = RegExp(r'^[0-9a-fA-F]{4}$');
final _hexOnly = RegExp(r'^[0-9a-fA-F]*$');

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

String _quote(String s) {
  final out = StringBuffer('"');
  for (final c in s.codeUnits) {
    switch (c) {
      case 0x22:
        out.write(r'\"');
      case 0x5c:
        out.write(r'\\');
      case 0x0a:
        out.write(r'\n');
      case 0x0d:
        out.write(r'\r');
      case 0x09:
        out.write(r'\t');
      default:
        if (c < 0x20) {
          out.write('\\u${c.toRadixString(16).padLeft(4, '0')}');
        } else {
          out.writeCharCode(c);
        }
    }
  }
  out.write('"');
  return out.toString();
}
