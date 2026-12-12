// The real I/O: files, streams, the working directory and colours.
import 'dart:convert';
import 'dart:io';

import 'package:igata/src/cli/io.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/memory_io.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('igata_io_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('files are written, checked for and read', () {
    final io = SystemIo();
    final file = p.join(dir.path, 'a.txt');
    expect(io.exists(file), isFalse);
    io.write(file, 'héllo');
    expect(io.exists(file), isTrue);
    expect(utf8.decode(io.read(file)), 'héllo');
  });

  test('a file is written in directories made for it', () {
    final io = SystemIo();
    final file = p.join(dir.path, 'lib', 'api', 'api.dart');
    io.write(file, 'x');
    expect(File(file).readAsStringSync(), 'x');
  });

  test('a file that is not there cannot be read', () {
    expect(
      () => SystemIo().read(p.join(dir.path, 'missing.json')),
      throwsA(
        isA<MissingFileException>().having(
          (e) => e.message,
          'message',
          'no such file or directory',
        ),
      ),
    );
  });

  test('a directory cannot be read as a file', () {
    expect(
      () => SystemIo().read(dir.path),
      throwsA(
        allOf(
          isA<CliIoException>().having((e) => e.message, 'message', isNotEmpty),
          isNot(isA<MissingFileException>()),
        ),
      ),
    );
  });

  test('a file cannot be written under a file', () {
    final io = SystemIo();
    final file = p.join(dir.path, 'a.txt');
    io.write(file, 'x');
    expect(
      () => io.write(p.join(file, 'inside.dart'), 'x'),
      throwsA(isA<CliIoException>()),
    );
  });

  test('stdout and stderr are the process streams', () {
    // A buffer in memory: nothing to close.
    // ignore: close_sinks
    final out = CapturedStdout();
    // A buffer in memory: nothing to close.
    // ignore: close_sinks
    final err = CapturedStdout();
    IOOverrides.runZoned(
      () {
        final io = SystemIo();
        io.out.write('result');
        io.err.write('error');
      },
      stdout: () => out,
      stderr: () => err,
    );
    expect(out.text, 'result');
    expect(err.text, 'error');
  });

  test('stdin is read to its end', () async {
    final input = GivenStdin([utf8.encode('{"a"'), utf8.encode(': "é"}')]);
    final bytes = await IOOverrides.runZoned(
      () => SystemIo().readStdin(),
      stdin: () => input,
    );
    expect(utf8.decode(bytes), '{"a": "é"}');
  });

  test('the working directory is the process one', () {
    expect(SystemIo().currentDirectory, Directory.current.path);
  });

  test('colours need a terminal that supports them and no NO_COLOR', () {
    final terminal = CapturedStdout(
      hasTerminal: true,
      supportsAnsiEscapes: true,
    );
    expect(ansiAllowed(terminal, const {}), isTrue);
    expect(ansiAllowed(terminal, const {'NO_COLOR': ''}), isFalse);
    expect(
      ansiAllowed(
        CapturedStdout(hasTerminal: true, supportsAnsiEscapes: false),
        const {},
      ),
      isFalse,
    );
    expect(ansiAllowed(CapturedStdout(), const {}), isFalse);
  });

  test("stderr's colours follow the process", () {
    final err = CapturedStdout(hasTerminal: true, supportsAnsiEscapes: true);
    expect(
      IOOverrides.runZoned(() => SystemIo().useAnsi, stderr: () => err),
      ansiAllowed(err, Platform.environment),
    );
  });
}
