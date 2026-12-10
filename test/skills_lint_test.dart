import 'package:skills_lint/skills_lint.dart';
import 'package:test/test.dart';

void main() {
  test('the skills in skills/ pass skills_lint', () async {
    final config = await ConfigParser.loadConfig();
    expect(config.parsingErrors, isEmpty);
    expect(config.directoryConfigs, isNotEmpty);
    expect(await validateSkills(config: config), isTrue);
  });
}
