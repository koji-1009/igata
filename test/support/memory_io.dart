import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:igata/igata.dart';
import 'package:path/path.dart' as p;

/// A [CliIo] whose writes stay in memory and whose reads see them first,
/// then the files under [root] on disk (when it has one).
///
/// It starts with only `files` (path relative to [currentDirectory] → text)
/// and `bytes` (path relative to it → bytes, which need not be UTF-8).
final class MemoryIo({
  Map<String, String> files = const {},
  Map<String, List<int>> bytes = const {},

  /// The directory read from disk, if any.
  final String? root,
}) implements CliIo {
  this {
    for (final entry in files.entries) {
      written[p.join(currentDirectory, entry.key)] = entry.value;
    }
    for (final entry in bytes.entries) {
      _bytes[p.join(currentDirectory, entry.key)] = Uint8List.fromList(
        entry.value,
      );
    }
    _initial.addAll(written.keys);
  }

  /// An I/O that reads the files under [dir] and works there.
  factory fromDirectory(String dir) =>
      MemoryIo(root: p.normalize(p.absolute(dir)));

  @override
  final String currentDirectory =
      root ?? p.join(p.rootPrefix(p.current), 'work');

  /// The files written (absolute path → text), the given ones first.
  final Map<String, String> written = {};
  final Set<String> _initial = {};
  final Map<String, Uint8List> _bytes = {};

  /// The files written by the command, by path relative to
  /// [currentDirectory].
  Map<String, String> get writtenByCommand => {
    for (final entry in written.entries)
      if (!_initial.contains(entry.key))
        p.relative(entry.key, from: currentDirectory): entry.value,
  };

  /// Paths whose writes fail.
  final Set<String> failingWrites = {};

  final StringBuffer _out = StringBuffer();
  final StringBuffer _err = StringBuffer();

  /// What was written to stdout.
  String get stdout => '$_out';

  /// What was written to stderr.
  String get stderr => '$_err';

  @override
  StringSink get out => _out;

  @override
  StringSink get err => _err;

  @override
  Uint8List read(String path) {
    final text = written[path];
    if (text != null) return Uint8List.fromList(utf8.encode(text));
    final bytes = _bytes[path];
    if (bytes != null) return bytes;
    if (root != null && p.isWithin(root!, path)) {
      final file = File(path);
      if (file.existsSync()) return file.readAsBytesSync();
    }
    throw MissingFileException();
  }

  @override
  bool exists(String path) =>
      written.containsKey(path) ||
      _bytes.containsKey(path) ||
      (root != null && p.isWithin(root!, path) && File(path).existsSync());

  @override
  void write(String path, String text) {
    if (failingWrites.contains(p.relative(path, from: currentDirectory))) {
      throw CliIoException('permission denied');
    }
    written[path] = text;
  }

  /// Runs the CLI with [args] against this I/O.
  Future<int> run(List<String> args) => runIgataCli(args, io: this);
}

/// A [Stdout] that keeps what is written to it, to stand for stdout or
/// stderr through [IOOverrides].
final class CapturedStdout() implements Stdout {
  final StringBuffer _text = StringBuffer();

  /// What was written.
  String get text => '$_text';

  @override
  void write(Object? object) => _text.write(object);

  @override
  void writeln([Object? object = '']) => _text.writeln(object);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
