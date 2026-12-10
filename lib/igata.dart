/// Typed Dart API clients from OpenAPI 3.0 / 3.1 / 3.2 documents.
///
/// Most projects run the `igata` command. This library is the same
/// generator as a function, for build tools and tests.
library;

export 'src/cli/io.dart' show CliIo, CliIoException, MissingFileException;
export 'src/cli/runner.dart' show runIgataCli;
export 'src/diagnostics.dart' show Diagnostic, GenerateError;
export 'src/generate.dart'
    show GenerateResult, barrelFile, generate, modelsFile, operationsFile;
export 'src/options.dart' show GenerateOptions, Naming, Serializer;
export 'src/version.dart' show packageVersion;
