/// JSON Pointer helpers. Locations are URI fragments: `#`, `#/paths/~1users`.
library;

/// Encodes one JSON Pointer token (`~` → `~0`, `/` → `~1`).
String escapeToken(String token) {
  for (var i = 0; i < token.length; i++) {
    final c = token.codeUnitAt(i);
    if (c == 0x7e || c == 0x2f) {
      return token.replaceAll('~', '~0').replaceAll('/', '~1');
    }
  }
  return token;
}

/// Decodes one JSON Pointer token (`~1` → `/`, `~0` → `~`).
String unescapeToken(String token) =>
    token.replaceAll('~1', '/').replaceAll('~0', '~');

/// The location of [token] under [at] (`#` + `a` is `#/a`).
String childPointer(String at, String token) => '$at/${escapeToken(token)}';

/// The tokens of a fragment that is not empty (without `#`), percent-decoded.
/// Returns `null` when it is not a JSON Pointer (`node`, an anchor).
List<String>? pointerTokens(String fragment) {
  if (!fragment.startsWith('/')) return null;
  return [
    for (final raw in fragment.substring(1).split('/'))
      unescapeToken(Uri.decodeComponent(raw)),
  ];
}
