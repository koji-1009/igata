# AGENTS.md

How to change igata without breaking README.md and `doc/`, which are the user-facing contract.

## Scope

igata makes two things from an OpenAPI 3.0 / 3.1 / 3.2 document, and only these:

- `igata generate`: `models.igata.dart` (the schemas as Dart types with their JSON codec), `operations.igata.dart` (one class per operation, its sealed result, the servers) and `api.dart` (the barrel).
- `lib/src/runtime/client.dart`: the runtime the operations run on (`IgataClient<TSchema>` over one `IgataHttpFetch` function); `igata init` copies it into a project, with an adapter for `dart:io`, `http` or `dio` if asked.

Do not add what README lists under "Not supported"; point to it when asked.
`dependencies` are `args`, `http_parser`, `io`, `path`, `stack_trace` and `yaml`, all used by the CLI. The runtime and the generated code import only `dart:` libraries and each other, and the models the serializer's package (`freezed_annotation`, `equatable`).
The exports of `lib/igata.dart` are public API under semver; so are the runtime's declarations and the shape of the generated code.

## Layout

- `lib/` is the whole package; `bin/igata.dart` only calls `runIgataCli`.
- `example/igata_example.dart` is the example pub.dev shows: `generate` as a library function, run as `dart run example/igata_example.dart <output directory>`.
- `test/`, `tool/` and `test_fixtures/` are not used by the package; `test_fixtures/` holds packages of their own (`publish_to: none`) for what needs other dependencies.
- `tmp/`, `.dart_tool/` and `.real-specs/` are ignored by git.

## Commands

```sh
dart pub get
dart test                          # spec cases, error cases, typing, round trips, CLI, library API, JSON parser, patterns, templates
dart test --coverage=coverage/json --branch-coverage --coverage-package='^igata$'   # dart test with line and branch coverage of igata; the round trips add the runtime's in coverage/runtime
dart run coverage:format_coverage --lcov --check-ignore --report-on=lib --fail-under=100 -i coverage -o coverage/lcov.info   # exits 1 where a line or branch of lib/ is not reached; coverage/lcov.info says which
dart analyze --fatal-infos
dart format lib example test/*.dart test/cli test/support test/roundtrip   # never test/spec (its expected.dart are outlines, not Dart) or test/typing (its expect_error lines stay where they are)
dart run tool/embed_templates.dart # after changing the runtime or an adapter
dart run build_version@2.2.1       # after changing version in pubspec.yaml: rewrites lib/src/version.dart (CI runs it with --check); pinned, raised by hand here and in ci.yml
dart run tool/real_specs.dart      # GitHub, Stripe, OpenAI, Discord, Petstore at pinned commits: generate with the AOT binary (timed), JSON = YAML, dart analyze --fatal-infos; CI runs it too, in four parts (`0 4` to `3 4`)
```

The two coverage commands and `dart analyze --fatal-infos` must pass before a change is done. When the generator changes, also run `dart run tool/real_specs.dart` and `diff -r` `.real-specs/out` against a copy from before: the output stays byte-identical unless the change means to alter it.

## Map

| Path | Role |
| --- | --- |
| `lib/igata.dart` | public API: `runIgataCli`, `generate`, options, diagnostics, `CliIo` |
| `lib/src/cli/` | `CommandRunner<int>` with `generate` (and `--check`), `init`, over an injected `CliIo`; exit codes; `--verbose` |
| `lib/src/config/` | `igata.yaml` (flat) |
| `lib/src/generate.dart` | `generate`: load, read the schemas, lower, emit |
| `lib/src/loader/` | JSON parser keeping key order and rejecting repeated keys; YAML; the document and what its `$ref`s and `$dynamicRef`s reach in it and other files, and the key a schema's reading is kept by (`document.dart`), its nodes and files (`nodes.dart`), a file's text, version, `$self` and URI references (`document_text.dart`), `$id`s and anchors (`resources.dart`) |
| `lib/src/ir/semantics_ir.dart`, `analyzer.dart` | Stage 1: what each schema admits, as far as Dart types can say it; `semantics_ir.dart` keeps `Info` and unions, `semantics/` its parts: kinds (`kinds.dart`), annotations (`doc.dart`), object and array facets and what they say alone (`object_facet.dart`, `array_facet.dart`), JSON values compared and written (`json_values.dart`); `analyzer.dart` keeps what is mutually recursive (reading, meet, restrict, unions, `not`, conditionals as read) |
| `lib/src/ir/analyzer/` | what Stage 1 reads apart from that: what keywords are, what they document, and the dialect (`keywords.dart`), cycles (`references.dart`), `if` (`conditionals.dart`), what `unevaluated*` reaches (`evaluations.dart`), union members' keys and discriminators (`union_members.dart`), object facets (`object_facets.dart`), infos as values (`infos.dart`), `oneOf`'s values two members admit (`one_of.dart`) |
| `lib/src/ir/keyword_sets.dart` | the keywords by the kind of value they ask of, and which a 3.0 Schema Object has |
| `lib/src/ir/refutation.dart`, `value_sets.dart` | the values a schema does not admit (`not`, `if`, `contains`), as sets; `refutation.dart` keeps what recurses through them, `refutation/` its parts: which keywords apply (`schema_keywords.dart`), whether a schema admits a value (`acceptance.dart`), the values and kinds it lists (`listing.dart`) |
| `lib/src/ir/patterns.dart`, `values.dart` | patterns as ECMA-262 reads them; listed values compared exactly; media types |
| `lib/src/ir/lowering.dart`, `nominal_ir.dart`, `name_allocator.dart` | Stage 2: declarations, names, read and write views, unions and how they decode |
| `lib/src/ir/lowering/` | what Stage 2 reads apart from declaring: how Dart types relate (`type_relations.dart`), object keys (`object_keys.dart`), multipart bytes (`parts.dart`), union variants (`variants.dart`), names (`names.dart`), which schemas differ by view (`view.dart`, `view_differences.dart`) |
| `lib/src/ir/operations.dart` | paths and operations: parameters, bodies, responses, servers |
| `lib/src/ir/operations/` | what operations are (`operation_ir.dart`), their names and `operationId`s (`names.dart`), Path Items (`paths.dart`), responses (`responses.dart`), servers (`servers.dart`), Encoding Objects (`encodings.dart`), fields of OpenAPI objects (`fields.dart`) |
| `lib/src/emit/` | Dart source: models (`model_emitter.dart`: plain, freezed and equatable classes over one codec), operations (`operation_emitter.dart`), codecs |
| `lib/src/emit/models/` | what `model_emitter.dart` writes of each declaration: classes (`classes.dart`), enums (`enums.dart`), unions (`unions.dart`), holders (`holders.dart`), tuples (`tuples.dart`), and what they share (`shared.dart`) |
| `lib/src/emit/operations/` | what `operation_emitter.dart` writes of each operation: the types it reads (`types.dart`), the request (`requests.dart`), the response decoded (`responses.dart`), the shapes a multipart or form response's values are read by (`shapes.dart`), the sealed result (`results.dart`), the operations as methods of the API's client (`extension.dart`), the servers (`servers.dart`) |
| `lib/src/runtime/client.dart` | the runtime; `lib/src/templates/templates.dart` embeds it and the adapters (`tool/embed_templates.dart`) |
| `README.md`, `doc/` | the contract: `cli.md` (commands, options, `igata.yaml`, exit codes, messages, the library API), `client.md` (the runtime, requests, results, servers), `recipes.md` (authentication, timeouts, cancellation, retries, logging and caching with each adapter), `types.md` (what most documents need: the type of each kind of schema, properties, decoding, views, media types, warnings), `type-rules.md` (the exact rules of what `types.md` says in short: keywords, unions, names, doc comments), `serializers.md` (freezed, equatable) |
| `tool/real_specs.dart` | public documents at pinned commits (`.real-specs/specs`), generated by the CLI compiled ahead of time and timed, each YAML form compared with its JSON form, the output analyzed in `.real-specs/out` with every lint but `unintended_html_in_doc_comment` (descriptions are their authors' CommonMark) |
| `test/spec/<name>/` | the specification: hand-written `input.json` / `input.yaml` → `expected.dart` (outline), `expected.warn`, `expected.info`, `options.json`; each schema is given an operation that uses it, not written in the outline (`readSpec` in `test/support/cases.dart`) |
| `test/errors/<name>/` | inputs the CLI rejects: `expected.err`, `expected.code` |
| `test/typing/<name>/` | static typing: `input.json` generated into a package with the recommended lints and strict analysis, beside `positive.dart` (no diagnostics) and `negative.dart` (the diagnostics its `// expect_error: <code>` lines name); `typing_test.dart` analyzes every plain spec case's output there too |
| `test/roundtrip/<name>/` | runtime behaviour: `input.json` generated with each serializer into a package with the recommended lints and strict analysis, the runtime its `lib/client.dart`, where `roundtrip.dart` runs as a test: JSON decoded and encoded back, where decoding fails, statuses, requests as sent; only what every emitter generates alike. `recipes/` runs `withAuth` and `cached` as `doc/recipes.md` writes them: change both together. For plain the package is `test_fixtures/roundtrip_e2e`, whose tests record the runtime's coverage; for freezed it is a copy of `test_fixtures/freezed_e2e`, built by build_runner, and for equatable one of `test_fixtures/equatable_e2e`; in both every spec case's output is analyzed too |
| `test/support/` | what the tests share: the spec cases, the outline of the output they compare (`outline.dart`), a `CliIo` in memory, the package the generated code is analyzed and run in |
| `test/generate_test.dart`, `test/json_parser_test.dart`, `test/patterns_test.dart`, `test/names_test.dart`, `test/diagnostics_test.dart`, `test/values_test.dart`, `test/schema_values_test.dart`, `test/semantics_test.dart`, `test/lowering_test.dart`, `test/source_test.dart` | the library API (`generate`, `read`, how diagnostics print), the JSON parser's values and syntax errors, patterns as ECMA-262 reads them, every reserved name `doc/type-rules.md` lists, diagnostics taken back and undone, which values bounds, lengths and `multipleOf` pass, which a schema admits and lists, the parts of what a schema admits (lengths, keys, value sets, facets), how enums are named and unions decode, the literals and doc comments written |
| `test/cli/` | the CLI in memory and as a process |
| `test_fixtures/adapters/` | the adapters, analyzed against the runtime with their HTTP libraries, and run against a local server (its `test/`, which `typing_test.dart` runs) |
| `test_fixtures/roundtrip_e2e/` | a package that depends on igata by its path (not a workspace member: a published package's pubspec that names a workspace member the archive leaves out breaks `dart pub global activate igata`), where `roundtrip_test.dart` generates the plain output and runs it; its `lib/client.dart` exports `lib/src/runtime/client.dart`, so that what the round trips run of the runtime is recorded as igata's |
| `test_fixtures/freezed_e2e/` | the package (`pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`) `roundtrip_test.dart` copies to build, run and analyze the freezed output in |
| `test_fixtures/equatable_e2e/` | the package `roundtrip_test.dart` copies to run and analyze the equatable output in |

## Rules

1. **Test first.** Reproduce with a failing spec case, error case or test before touching `lib/`.
2. **Expectations are written by hand**, from the rules `doc/` states; where a rule is missing, write it first. Check every line of `expected.dart` against JSON Schema semantics; never copy generator output into an expectation. When output and expectation differ, either may be wrong.
3. **Types follow what the schema accepts**, as closely as Dart allows, and decoding accepts every value the schema does that the Dart type holds; never what another generator prints. A keyword that asks what no Dart type says (how many items match a `contains`) is ignored as `doc/` says; write no analysis only to decide whether to warn of it.
4. **Every line and branch is reached.** The tests run every line of `lib/` and take every branch (the coverage commands). Remove a branch no input reaches instead of testing it artificially.
5. **Real documents only.** Write code for documents as APIs publish them, not for pathological inputs. Show a pattern in a real document (one `tool/real_specs.dart` reads, or another an API publishes, named in the pull request) before calling it a defect. Unsupported or malformed input that real documents have is a located error (exit code 65) or a warning.
6. **README and `doc/` are the contract.** A user-observable change (output, warnings, CLI, runtime) updates them in the same change.
7. **Plain, not clever.** No guessing, no rescuing malformed schemas, no warnings for authors' mistakes. The specification's letter is the default; where documents broadly mean something else (`nullable` in 3.0), an option reads them that way and `doc/` states the convention.
8. **Deterministic.** The same input gives the same bytes; names and order come from the document and fixed rules only.

## Reviews

A review finding, a person's or a tool's, is a claim to check, not a task. Before changing anything for it:

1. Reproduce it with an input. One that does not reproduce is answered, not fixed.
2. Find what it is about in a real document (rule 5). Without one, change nothing but these: a crash, generated code that does not compile, valid JSON that decodes to a wrong value or fails to decode, or a regression of the change under review.
3. Where the code and `doc/` disagree on what no real document has, make `doc/` say less, not the code do more. Do not add a rule to `doc/` for it.
4. Fix a finding in the pull request it is about. One that needs a pull request of its own needs a real document of its own; a review of a fix does not start another round of fixes without one.

Say of each finding not taken why, in one line.

## CLI rules

https://github.com/dart-lang/skills/blob/main/skills/dart-build-cli-app/SKILL.md

## Commits

[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/): `type(scope): description`, imperative, lower case, no period. Types: `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `build`, `ci`, `chore`; scopes: `cli`, `runtime`, `yaml`, `ref`, `freezed`. A behaviour change goes in one commit with its tests and docs; a breaking change uses `!` and a `BREAKING CHANGE:` footer.

## Changelog

A user-observable change adds one short line to `CHANGELOG.md` under `## Unreleased`: what changes for a user of the last release, `**Breaking**:` first where it is one. The rule itself goes in `doc/`, not here. What was never released (a fix of an unreleased change) gets no line. The release commit (`chore: release x.y.z`) sets the version by semver in `pubspec.yaml` and `lib/src/version.dart` and renames `Unreleased`.
