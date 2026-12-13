# AGENTS.md

How to change igata without breaking README.md and `doc/`, which are the user-facing contract.

## Scope

igata makes two things from an OpenAPI 3.0 / 3.1 / 3.2 document, and only these:

- `igata generate`: `models.igata.dart` (the schemas as Dart types with their JSON codec), `operations.igata.dart` (one class per operation, its sealed result, the servers) and `api.dart` (the barrel).
- `lib/src/runtime/client.dart`: the runtime the operations run on (`ApiClient<TSchema>` over one `HttpFetch` function); `igata init` copies it into a project, with an adapter for `dart:io`, `http` or `dio` if asked.

Do not add what README lists under "Not supported"; point to it when asked.
`dependencies` are `args`, `io`, `path`, `stack_trace` and `yaml`, all used by the CLI. The runtime and the generated code import only `dart:` libraries and each other, and the models the serializer's package (`freezed_annotation`, `equatable`).
The exports of `lib/igata.dart` are public API under semver; so are the runtime's declarations and the shape of the generated code.

## Layout

- `lib/` is the whole package; `bin/igata.dart` only calls `runIgataCli`.
- `test/`, `tool/` and `test_fixtures/` are not used by the package; `test_fixtures/` holds packages of their own (`publish_to: none`) for what needs other dependencies.
- `tmp/`, `.dart_tool/` and `.real-specs/` are ignored by git.

## Commands

```sh
dart pub get
dart test                          # spec cases, error cases, typing, round trips, CLI, library API, JSON parser, patterns, templates, version, skills
dart run tool/coverage.dart        # dart test with line and branch coverage: prints each line of lib/ no test runs and each branch no test takes
dart analyze --fatal-infos
dart format lib test/*.dart test/cli test/support test/roundtrip   # never test/spec (its expected.dart are outlines, not Dart) or test/typing (its expect_error lines stay where they are)
dart run tool/embed_templates.dart # after changing the runtime or an adapter
dart run tool/real_specs.dart      # GitHub, Stripe, OpenAI, Discord, Petstore at pinned commits: generate with the AOT binary (timed), JSON = YAML, dart analyze --fatal-infos
```

`dart run tool/coverage.dart` (which runs `dart test`) and `dart analyze --fatal-infos` must pass before a change is done. When the generator changes, also run `dart run tool/real_specs.dart` and `diff -r` `.real-specs/out` against a copy from before: the output stays byte-identical unless the change means to alter it.

## Map

| Path | Role |
| --- | --- |
| `lib/igata.dart` | public API: `runIgataCli`, `generate`, options, diagnostics, `CliIo` |
| `lib/src/cli/` | `CommandRunner<int>` with `generate`, `check`, `init`, over an injected `CliIo`; exit codes; `--json`, `--verbose` |
| `lib/src/config/` | `igata.yaml` (flat) and the file `init --config` writes |
| `lib/src/generate.dart` | `generate`: load, read the schemas, lower, emit |
| `lib/src/loader/` | JSON parser keeping key order and rejecting repeated keys; YAML; versions; `$ref`, `$id`, `$anchor`, `$dynamicRef`, other files |
| `lib/src/ir/semantics_ir.dart`, `analyzer.dart` | Stage 1: what each schema admits, as far as Dart types can say it |
| `lib/src/ir/refutation.dart`, `value_sets.dart` | the values a schema does not admit (`not`, `if`, `contains`), as sets |
| `lib/src/ir/item_counts.dart` | `contains` counts and the items `unevaluatedItems` reaches |
| `lib/src/ir/patterns.dart`, `values.dart` | patterns as ECMA-262 reads them; listed values compared exactly; media types |
| `lib/src/ir/lowering.dart`, `nominal_ir.dart`, `name_allocator.dart` | Stage 2: declarations, names, read and write views, unions and how they decode |
| `lib/src/ir/operations.dart` | paths and operations: parameters, bodies, responses, servers |
| `lib/src/emit/` | Dart source: models (`model_emitter.dart`: plain, freezed and equatable classes over one codec), operations, codecs, and the outline the spec cases compare |
| `lib/src/runtime/client.dart` | the runtime; `lib/src/templates/templates.dart` embeds it and the adapters (`tool/embed_templates.dart`) |
| `README.md`, `doc/` | the contract: `cli.md` (commands, options, `igata.yaml`, exit codes, messages, the library API), `client.md` (the runtime, requests, results, servers), `recipes.md` (authentication, timeouts, cancellation, retries, logging and caching with each adapter), `types.md` (every typing rule, names, decoding, warnings), `serializers.md` (freezed, equatable) |
| `skills/igata-openapi-client/SKILL.md` | the agent skill the package ships, for projects that use a generated client; `skills_lint.yaml` configures the `skills_lint` check `test/skills_lint_test.dart` runs |
| `tool/coverage.dart` | `dart test` with line and branch coverage into `coverage/`, the runtime's from the round-trip package that runs it, read with package:coverage (its `HitMap`), which `dart test` writes it with; writes `coverage/lcov.info`, prints what of `lib/` no test reaches and exits 1 where there is any |
| `tool/real_specs.dart` | public documents at pinned commits (`.real-specs/specs`), generated by the CLI compiled ahead of time and timed, each YAML form compared with its JSON form, the output analyzed in `.real-specs/out` with every lint but `unintended_html_in_doc_comment` (descriptions are their authors' CommonMark) |
| `test/spec/<name>/` | the specification: hand-written `input.json` / `input.yaml` → `expected.dart` (outline), `expected.warn`, `expected.info`, `options.json` |
| `test/errors/<name>/` | inputs the CLI rejects: `expected.err`, `expected.code` |
| `test/typing/<name>/` | static typing: `input.json` generated into a package with the recommended lints and strict analysis, beside `positive.dart` (no diagnostics) and `negative.dart` (the diagnostics its `// expect_error: <code>` lines name); `typing_test.dart` analyzes every plain spec case's output there too |
| `test/roundtrip/<name>/` | runtime behaviour: `input.json` generated with each serializer into a package with the recommended lints and strict analysis, the runtime its `lib/client.dart`, where `roundtrip.dart` runs as a test: JSON decoded and encoded back, where decoding fails, statuses, requests as sent; only what every emitter generates alike. For freezed the package is a copy of `test_fixtures/freezed_e2e`, built by build_runner, and for equatable one of `test_fixtures/equatable_e2e`; in both every spec case's output is analyzed too |
| `test/support/` | what the tests share: the spec cases, a `CliIo` in memory, the package the generated code is analyzed and run in |
| `test/generate_test.dart`, `test/json_parser_test.dart`, `test/patterns_test.dart` | the library API (`generate`, `read`, how diagnostics print), the JSON parser's values and syntax errors, patterns as ECMA-262 reads them |
| `test/cli/` | the CLI in memory and as a process |
| `test_fixtures/adapters/` | the adapters, analyzed against the runtime with their HTTP libraries, and run against a local server (its `test/`, which `typing_test.dart` runs) |
| `test_fixtures/freezed_e2e/` | the package (`pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`) `roundtrip_test.dart` copies to build, run and analyze the freezed output in |
| `test_fixtures/equatable_e2e/` | the package `roundtrip_test.dart` copies to run and analyze the equatable output in |

## Rules

1. **Test first.** Reproduce with a failing spec case, error case or test before touching `lib/`.
2. **Expectations are written by hand**, from the rules `doc/` states; where a rule is missing, write it first. Check every line of `expected.dart` against JSON Schema semantics; never copy generator output into an expectation. When output and expectation differ, either may be wrong.
3. **Types follow what the schema accepts**, as closely as Dart allows, and decoding accepts every value the schema does that the Dart type holds; never what another generator prints.
4. **Every line and branch is reached.** The tests run every line of `lib/` and take every branch (`tool/coverage.dart`). Remove a branch no input reaches instead of testing it artificially.
5. **Real documents only.** Write code for documents as APIs publish them, not for pathological inputs. Unsupported or malformed input that real documents have is a located error (exit code 65) or a warning.
6. **README and `doc/` are the contract.** A user-observable change (output, warnings, CLI, runtime) updates them in the same change.
7. **Plain, not clever.** No guessing, no rescuing malformed schemas, no warnings for authors' mistakes. The specification's letter is the default; where documents broadly mean something else (`nullable` in 3.0), an option reads them that way and `doc/` states the convention.
8. **Deterministic.** The same input gives the same bytes; names and order come from the document and fixed rules only.

## CLI rules (dart-lang/skills `dart-build-cli-app`)

1. Never call `exit()`: commands return an exit code (`package:io` `ExitCode`), and `bin/igata.dart` sets `exitCode`.
2. `bin/igata.dart` is a thin entrypoint: `exitCode = await runIgataCli(args);`. Everything else is in `lib/src/`, testable in memory.
3. Results and an explicit `--help` go to stdout; errors, warnings, notes and usage after a usage error (exit code 64) go to stderr. No `print`.
4. ANSI colours only when stderr has a terminal that supports them and `NO_COLOR` is unset.
5. Read arguments with `results.flag()`, `results.option()`, `results.multiOption()`. No `Chain.capture`; an internal error prints `Trace.from(st).terse` under `--verbose`.
6. To run the `dart` command (tests only), use `package:cli_util`'s `dartExecutable`, never `Platform.resolvedExecutable`.
7. `pubspec.yaml` declares the `igata` executable, for `dart run igata` and `dart install igata`. A cache, if one is ever needed, goes under `.dart_tool/igata/`.

## Commits

[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/): `type(scope): description`, imperative, lower case, no period. Types: `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `build`, `ci`, `chore`; scopes: `cli`, `runtime`, `yaml`, `ref`, `freezed`. A behaviour change goes in one commit with its tests and docs; a breaking change uses `!` and a `BREAKING CHANGE:` footer.
