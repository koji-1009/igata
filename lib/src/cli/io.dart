import 'dart:io' as io;
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// What the CLI needs from the outside world, so that it runs the same against
/// the real system ([SystemIo]) and in memory in tests.
abstract interface class CliIo {
  /// Standard output: results and `--help` only.
  StringSink get out;

  /// Standard error: errors, warnings, notes and usage after a usage error.
  StringSink get err;

  /// The working directory, absolute.
  String get currentDirectory;

  /// Whether ANSI escapes may be written to [err].
  bool get useAnsi;

  /// The bytes of the file at [path]. Throws [MissingFileException] when
  /// there is none, [CliIoException] when it cannot be read.
  Uint8List read(String path);

  /// The bytes of standard input, read to its end.
  Future<Uint8List> readStdin();

  /// Whether a file exists at [path].
  bool exists(String path);

  /// Writes [text] to [path], making its directories. Throws [CliIoException].
  void write(String path, String text);
}

/// An I/O failure; the message says what went wrong.
class CliIoException implements Exception {
  /// Creates the exception.
  CliIoException(this.message);

  /// What went wrong, without the file's path (`permission denied`).
  final String message;

  @override
  String toString() => message;
}

/// A file that does not exist.
class MissingFileException extends CliIoException {
  /// Creates the exception.
  MissingFileException() : super('no such file or directory');
}

/// Whether ANSI escapes may be written to [sink]: it is a terminal that
/// supports them, and [environment] does not set `NO_COLOR`.
bool ansiAllowed(io.Stdout sink, Map<String, String> environment) =>
    sink.hasTerminal &&
    sink.supportsAnsiEscapes &&
    !environment.containsKey('NO_COLOR');

/// The real [CliIo] over `dart:io`.
final class SystemIo implements CliIo {
  /// Creates the real I/O.
  SystemIo();

  @override
  StringSink get out => io.stdout;

  @override
  StringSink get err => io.stderr;

  @override
  String get currentDirectory => io.Directory.current.path;

  @override
  bool get useAnsi => ansiAllowed(io.stderr, io.Platform.environment);

  @override
  Uint8List read(String path) {
    final file = io.File(path);
    try {
      return file.readAsBytesSync();
    } on io.PathNotFoundException {
      throw MissingFileException();
    } on io.FileSystemException catch (e) {
      throw CliIoException(e.osError?.message ?? e.message);
    }
  }

  @override
  Future<Uint8List> readStdin() async {
    final bytes = BytesBuilder(copy: false);
    await io.stdin.forEach(bytes.add);
    return bytes.takeBytes();
  }

  @override
  bool exists(String path) => io.File(path).existsSync();

  @override
  void write(String path, String text) {
    try {
      io.Directory(p.dirname(path)).createSync(recursive: true);
      io.File(path).writeAsStringSync(text);
    } on io.FileSystemException catch (e) {
      throw CliIoException(e.osError?.message ?? e.message);
    }
  }
}
