// What a schema read more than once says once: diagnostics added, taken back
// and undone.
import 'package:igata/src/diagnostics.dart';
import 'package:test/test.dart';

void main() {
  late Diagnostics diagnostics;
  setUp(() => diagnostics = Diagnostics());

  List<String> warnings() => [for (final w in diagnostics.warnings) '$w'];
  List<String> infos() => [for (final i in diagnostics.infos) '$i'];

  /// Runs [body] and undoes what it says, but where [keep].
  void undone(void Function() body, {bool keep = false}) =>
      diagnostics.undone(body, keepIf: (_) => keep);

  test('a warning or note is added once', () {
    diagnostics
      ..warn('#/a', 'x')
      ..warn('#/a', 'x')
      ..info('#/a', 'x')
      ..info('#/a', 'x');
    expect(warnings(), ['#/a: x']);
    expect(infos(), ['#/a: x']);
  });

  test('a warning taken back can be added again', () {
    diagnostics
      ..warn('#/a', 'x')
      ..retract('#/a', 'x');
    expect(warnings(), isEmpty);
    diagnostics.warn('#/a', 'x');
    expect(warnings(), ['#/a: x']);
  });

  test('what is undone can be added again', () {
    undone(() {
      diagnostics
        ..warn('#/a', 'x')
        ..info('#/a', 'x');
    });
    expect(warnings(), isEmpty);
    expect(infos(), isEmpty);
    diagnostics
      ..warn('#/a', 'x')
      ..info('#/a', 'x');
    expect(warnings(), ['#/a: x']);
    expect(infos(), ['#/a: x']);
  });

  test('a warning whose taking back is undone is where it was, once', () {
    diagnostics
      ..warn('#/a', 'x')
      ..warn('#/b', 'x');
    undone(() => diagnostics.retract('#/a', 'x'));
    expect(warnings(), ['#/a: x', '#/b: x']);
    diagnostics.warn('#/a', 'x');
    expect(warnings(), ['#/a: x', '#/b: x']);
  });

  test('what is kept is undone with what is around it', () {
    undone(() => undone(() => diagnostics.warn('#/a', 'x'), keep: true));
    expect(warnings(), isEmpty);
    undone(() => diagnostics.warn('#/a', 'x'), keep: true);
    expect(warnings(), ['#/a: x']);
  });

  test('what throws is undone', () {
    expect(
      () => diagnostics.undone<void>(() {
        diagnostics.warn('#/a', 'x');
        throw const FormatException();
      }, keepIf: (_) => true),
      throwsFormatException,
    );
    expect(warnings(), isEmpty);
  });

  group('gather', () {
    setUp(() {
      diagnostics
        ..info('#/a', 'x')
        ..info('#/b', 'x')
        ..info('#/b', 'y')
        ..info('#/c', 'x')
        ..info('#/d', 'x');
    });

    test('says at one place what was said at several since', () {
      diagnostics.gather(1, 'x', {'#/a', '#/b', '#/c'}, '#/all');
      expect(infos(), ['#/a: x', '#/b: y', '#/d: x', '#/all: x']);
      // Taken back, they can be added again.
      diagnostics.info('#/b', 'x');
      expect(infos().last, '#/b: x');
    });

    test('undone, each is where it was, once', () {
      const before = ['#/a: x', '#/b: x', '#/b: y', '#/c: x', '#/d: x'];
      undone(() => diagnostics.gather(0, 'x', {'#/b', '#/c'}, '#/all'));
      expect(infos(), before);
      diagnostics.info('#/b', 'x');
      expect(infos(), before);
    });
  });
}
