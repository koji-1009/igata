// The real I/O: files, output streams and the working directory.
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

  /// What the system says of [run], which fails on a file.
  String systemMessage(void Function() run) {
    try {
      run();
    } on FileSystemException catch (e) {
      return e.osError!.message;
    }
    fail('no error');
  }

  test('a directory cannot be read as a file', () {
    final message = systemMessage(() => File(dir.path).readAsBytesSync());
    expect(
      () => SystemIo().read(dir.path),
      throwsA(
        allOf(
          isA<CliIoException>().having((e) => e.message, 'message', message),
          isNot(isA<MissingFileException>()),
        ),
      ),
    );
  });

  test('a file cannot be written under a file', () {
    final io = SystemIo();
    final file = p.join(dir.path, 'a.txt');
    io.write(file, 'x');
    final message = systemMessage(
      () => Directory(file).createSync(recursive: true),
    );
    expect(
      () => io.write(p.join(file, 'inside.dart'), 'x'),
      throwsA(
        isA<CliIoException>().having((e) => e.message, 'message', message),
      ),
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

  test('the working directory is the process one', () {
    expect(SystemIo().currentDirectory, Directory.current.path);
  });
}
