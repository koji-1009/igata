import 'dart:io';

import 'package:igata/igata.dart';

Future<void> main(List<String> args) async {
  exitCode = await runIgataCli(args);
}
