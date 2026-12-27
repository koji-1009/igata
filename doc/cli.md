# CLI and library API

## Commands

```sh
igata generate openapi.yaml -o lib/api               # write the files
igata generate                                       # input and output from igata.yaml
igata generate --check                               # CI: exit 1 if a generated file is stale
igata init -o lib/api -a http                        # client.dart and http_fetch.dart
```

### `generate`

`generate` writes `api.dart`, `models.igata.dart` and `operations.igata.dart` in the output directory, making it as needed, and prints `wrote <path>` on stdout for each file once it is written (paths relative to the working directory).

| Option | `igata.yaml` | Meaning |
| --- | --- | --- |
| `[input]` | `input` | the OpenAPI document, JSON or YAML |
| `-o`, `--output <dir>` | `output` | the output directory |
| `-c`, `--config <file>` | | the config file (default: `igata.yaml` in the working directory, when there is one) |
| `-s`, `--serializer` | `serializer` | how models are written: `plain` (default), `freezed` or `equatable`; see [serializers](serializers.md) |
| `--name <Name>` | `name` | the prefix of the names the API itself gets: `<Name>Schema`, `<Name>Client`, `<Name>OperationBase`, `<Name>Operations`, `<Name>Servers` (default `Api`); a Dart type name in PascalCase (`[A-Z][A-Za-z0-9]*`) |
| `--client <uri>` | `client` | the runtime's import URI from the output directory (default `client.dart`); see below |
| `--[no-]loose-nullable` | `loose_nullable` | in 3.0, read `nullable: true` as "this schema or null" (default: off); see [types](types.md#nullable-30) |
| `--[no-]binary-format` | `binary_format` | in 3.1 and 3.2, read `format: binary` as bytes, as 3.0 does (default: off: a string, as OpenAPI 3.1 says); see [types](types.md#media-types) |
| `--[no-]only-used` | `only_used` | declare only the types the operations reach (default: off: every schema in `components.schemas` too); see below |
| `--check` | | write nothing, and compare the files instead; see below |

- The input is the argument, or else `input` in the config file; the output is `-o`, or else `output` in the config file. Without one of them, or with two arguments, it is a usage error.
- `--client` is written as given in `import` and `export` directives. Where it is a relative path to a `.dart` file (the default `client.dart`, or `../client.dart` for one runtime shared by several APIs) and no file is there, `generate` writes the runtime there too. An existing runtime is never overwritten: it is yours (see [client](client.md#owning-the-runtime)). A `package:` URI names a runtime elsewhere, which `generate` does not write.
- `--only-used` leaves out of `models.igata.dart` each type that no operation's parameters, bodies, responses or headers reach, by themselves or through another type. A schema that only `webhooks` or `callbacks` refer to is left out, as those are not read.
  - The schemas a parameter, header or body gives for what the operation takes or gives as text, bytes or a stream of untyped items stay too, for you to encode and decode it with: `Chunk`, where `text/event-stream` has `schema: { $ref: Chunk }`, and `Filter`, where a parameter's `content` has it. A `contentSchema` is not read, and keeps none. Where a `$dynamicRef` in such a schema reaches another schema by where it is read from, types that only one of the readings has, or the other view, may stay too.
  - A type that stays has the name it has without the option, a number in it included (`User2`, where the `User` before it is left out), and `operations.igata.dart` is the same.
  - A type that is a variant of a union that is left out stays without `implements` of it. Of a schema with two views (`Account` and `AccountInput`), only the view that is reached stays.
  - Errors, warnings and notes are those without the option, also of the schemas left out.
- `--check` writes nothing. It compares `api.dart`, `models.igata.dart` and `operations.igata.dart` with the files in the output directory. For each that differs, is missing or is not UTF-8, it prints `<path>: out of date; run igata generate` on stderr, and exits with code 1.
  - The runtime is not compared, there or not: it is yours.
  - Warnings and notes are printed as `generate` prints them.

### `init`

`init` writes the runtime, `client.dart`, into the output directory, which it makes as needed.

| Option | Meaning |
| --- | --- |
| `-o`, `--output <dir>` | the directory (default `lib/api`) |
| `-a`, `--adapter` | also write an `IgataHttpFetch` over an HTTP library: `dart_io` (`io_fetch.dart`), `http` (`http_fetch.dart`, needs `http`) or `dio` (`dio_fetch.dart`, needs `dio`) |
| `-f`, `--force` | overwrite files that exist |

Without `--force`, where one of the files exists, `init` writes none of them and fails with exit code 73: `lib/api/client.dart: already exists (use --force to overwrite)`.

### Global options

| Option | Meaning |
| --- | --- |
| `-h`, `--help` | print the usage on stdout |
| `--version` | print the version on stdout: `igata <version>` |
| `-v`, `--verbose` | print the stack trace of an internal error |

A command line without a command is a usage error (`Missing command.`).

## `igata.yaml`

```yaml
input: openapi.yaml
output: lib/api
serializer: freezed          # plain | freezed | equatable
name: Api                    # ApiSchema, ApiClient, ApiOperationBase, ApiOperations, ApiServers
client: client.dart          # the runtime's import URI from the output directory
loose_nullable: false        # read 3.0 nullable: true as "this schema or null"
binary_format: false         # read 3.1 and 3.2 format: binary as bytes, as 3.0 does
only_used: false             # declare only the types the operations reach
```

- `generate` reads `igata.yaml` from the working directory when there is one, or the file `--config` names.
- `input` and `output` are relative to the config file. Every key is optional; the command line wins over the file, and the file over the defaults.
- A key not listed here, a value of the wrong kind (a string for `loose_nullable`), an empty string, a choice not among those offered, or a `name` that is no Dart type name in PascalCase is an error at its line: `igata.yaml:3:13: serializer must be one of plain, freezed, equatable, not json`.

## Output files

| File | Content |
| --- | --- |
| `api.dart` | exports the runtime (`--client`), `models.igata.dart` and `operations.igata.dart` |
| `models.igata.dart` | the schemas' declarations and their JSON codec; imports nothing but the runtime's `IgataBinaryContent` and `IgataServerSentEvent` (`show IgataBinaryContent, IgataServerSentEvent`), each where a type names it (and `freezed_annotation` under freezed, `equatable` under equatable) |
| `operations.igata.dart` | the operations, their results, the client's name (`typedef ApiClient = IgataClient<ApiSchema>;`, written for a document without operations too), the extension of methods and the servers; imports `dart:typed_data` where a type is `Uint8List`, the runtime, and the models where an operation names one |
| `client.dart` | the runtime, where `generate` writes it (above); yours from then on |

- Each file starts with `// Generated by igata <version>. Do not edit.`, naming the version that wrote it, and `// dart format off`.
  - The files are laid out by igata and `dart format` leaves them as they are, so `--check` gives the same answer whatever formatter or SDK runs after it.
  - After upgrading igata, `--check` fails until the files are generated again, at least for that line. So the generated files are those the igata in `pubspec.lock` writes.
- The models and operations files go on with `// ignore_for_file: type=lint` and `// ignore_for_file: deprecated_member_use_from_same_package` (a `deprecated` schema or property is `@Deprecated`, and the generated code itself uses it). igata's own tests analyze the output without the `type=lint` line, with `package:lints/recommended.yaml` and strict casts, inference and raw types, and expect no diagnostic.
- The runtime and the adapters, which are yours, start with `// Written by igata <version>. This file is yours to edit.`, whether `generate` or `init` writes them. As `generate` leaves an existing runtime alone, an upgrade of igata changes that line only where `init --force` writes the file again.
- The same document and options give the same bytes: names and order come from the document and fixed rules only.

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | success |
| 1 | `generate --check` found a file that differs |
| 64 | a usage error: an unknown option or value, a missing input or output, `--name` not a PascalCase name, `--client` empty |
| 65 | an error in the document: syntax, a `$ref` that does not resolve, an unsupported version, a field OpenAPI requires that is missing or of the wrong kind, a referenced file that cannot be read |
| 70 | a bug in igata |
| 73 | `init` would overwrite a file |
| 74 | a file cannot be written; the files written before it are named on stdout |
| 78 | the config file or the input document cannot be read: missing, not UTF-8, or (the config file) not valid |

## Messages

- Errors, warnings and notes go to stderr, as `location: message`, `location: warning: message` and `location: info: message`; results and `--help` go to stdout.
- A **warning** says that a part of the document has a meaning the output does not have. Examples are a keyword ignored because no Dart type says what it asks, so the type admits values the schema does not, and two `oneOf` members that decoding cannot tell apart.
- A **note** (`info`) says that a part is typed wider than it says, admitting more values, where nothing needs to change: a list whose items differ by position is `List<Object?>`.
- Neither fails the command. Each is listed once, in document order: those in `components.schemas` first, then the others, then those in other files, by their paths. Every one is described in [types](types.md#warnings-and-notes).
- The location is a JSON Pointer into the document (`#/components/schemas/User/properties/id`; an operation of a path whose Path Item is a `$ref` is named under that path, `#/paths/~1health/get`), prefixed by the path of another file from the document's folder (`schemas/User.yaml#/properties/id`, on Windows `schemas\User.yaml#/properties/id`), or the line and column of a syntax error (`4:39: trailing comma`; `common.json:3:5` in another file).
- A usage error prints its message, an empty line and the usage. A bug in igata prints `internal error (a bug in igata): <error>`, then the stack trace with `--verbose`, or `Run with --verbose for the stack trace.`

## Formats

- A byte order mark before a document's text is not part of it. A document whose text starts with `{` (after white space) is JSON; any other is YAML. An empty document is read as JSON, so it is a syntax error (`1:1: unexpected end of input`).
- JSON is read keeping the order of keys; a key repeated in one object is an error, as are the other syntax errors, at their line and column.
- YAML is YAML 1.2 (core schema), read by `package:yaml`.
  - Keys are text (`200:` is `"200"`), an alias as a key that of the node it names, a mapping or sequence what is written. A key repeated in one mapping is an error, also two that are one text (`200:` and `'200':`) or one number (`1:` and `1.0:`).
  - The tags of the core schema (`!!str 200`) say what a value is; `!` alone says that it is a string (`! 200`); any other (`!include`, `!!binary`) is an error. So is one written out (`!<tag:yaml.org,2002:str>`), and a `!!float` of one digit (`!!float 8`), which `package:yaml` does not read.
  - A number keeps its notation (`1.50`). `.inf`, `-.inf` and `.nan`, which no JSON number is, are an error (`7:16: .inf is not a JSON number`).
  - An alias is the node it names, so a path item shared by an alias is one path item. An alias inside the node it names is an error.
  - The merge key `<<` is YAML 1.1, so it is an ordinary key, with a warning.
- The `openapi` field must be a string `3.0.x`, `3.1.x` or `3.2.x`; a `swagger` field (Swagger 2.0) is an error.
- A `$ref` to another file resolves against the base URI where it is (the file it is in, an `$id` around it, or the `$self` of the document or of the file it is in; see [typing rules](type-rules.md#ref)), and the file is read from disk once. A URL of another scheme (`https:`) is an error, as nothing is fetched. Each file is JSON or YAML by its own text.

## Library API

```dart
import 'dart:io';

import 'package:igata/igata.dart';
import 'package:path/path.dart' as p;

void main() {
  final file = File('openapi.yaml');
  try {
    final result = generate(
      file.readAsStringSync(),
      url: file.absolute.uri,
      read: (url) => File.fromUri(url).readAsStringSync(),
      options: const GenerateOptions(serializer: Serializer.freezed),
    );
    for (final w in result.warnings) {
      stderr.writeln('${w.at}: warning: ${w.message}');
    }
    for (final MapEntry(:key, :value) in result.files.entries) {
      File(p.join('lib', 'api', key)).writeAsStringSync(value);
    }
  } on GenerateError catch (e) {
    stderr.writeln('${e.at}: ${e.message}');
  }
}
```

- `generate(text, url:, read:, options:)` returns a `GenerateResult`:
  - `files`: `api.dart`, `models.igata.dart` and `operations.igata.dart` by name (`barrelFile`, `modelsFile` and `operationsFile`);
  - `warnings` and `infos`: `Diagnostic`s with `at` and `message`, as the CLI prints them.

  It throws `GenerateError` (`at`, `message`) for a document it cannot generate from. Both print as `<at>: <message>`. A `name` of the options that is no Dart type name in PascalCase, or an empty `client`, is an `ArgumentError`. It does not write the runtime: the CLI does, or `init`.
- `url` is where the document was read, against which `$ref`s to other files resolve.
- `read(url)` returns the text of such a file, which is always a `file:` URL. What it throws is reported as text (`cannot read common.json: Exception: gone`). Without `read`, a `$ref` to another file is an error (`cannot read common.json: no read function was given`).
- `GenerateOptions` has the CLI's options as fields: `serializer` (`Serializer.plain`, `.freezed`, `.equatable`), `name`, `client`, `looseNullable`, `binaryFormat`, `onlyUsed`, and `version`, the version the first line of each file names (default: this package's, `packageVersion`).
- `runIgataCli(args, io:)` runs the CLI and returns its exit code; `io` is a `CliIo` (stdout, stderr, the working directory, and reading and writing files), the real system by default. igata's own tests run the CLI in memory through it.
