/// What operations are, as the emitter writes them: parameters, bodies,
/// responses, servers.
library;

import 'dart:convert';

import '../nominal_ir.dart';
import '../semantics_ir.dart';
import '../values.dart';

/// Where a parameter is.
enum ParamIn {
  /// In the path.
  path,

  /// In the query.
  query,

  /// The whole query string (3.2).
  querystring,

  /// A header.
  header,

  /// A cookie.
  cookie,
}

/// A parameter of an operation.
final class ParamIR({
  /// Its name in the request.
  required final String json,

  /// Its Dart name.
  required final String name,

  /// Where it is.
  required final ParamIn location,

  /// Its type (nullable when it is optional).
  required final DartType type,

  /// Whether the call must pass it.
  required final bool required,

  /// Its serialization style.
  required final String style,

  /// Whether arrays and objects explode.
  required final bool explode,

  /// Whether reserved characters are sent as they are: in a query, and in
  /// 3.2 in a path and a form-style cookie.
  required final bool allowReserved,

  /// Its documentation.
  required final Doc doc,

  /// Whether its text is percent-encoded: a header of OpenAPI 3.0 or 3.1
  /// defined by `schema`, whose `simple` style is RFC 6570's (3.2 sends
  /// headers as they are).
  final bool percentEncoded = false,

  /// Where its `content` is `application/x-www-form-urlencoded`: the
  /// encoding of its properties that `encoding` names. The call passes the
  /// object, which is sent as that form: the query string itself (in
  /// `querystring`), or the value of the parameter.
  final Map<String, FieldEncoding>? form,
});

/// How a form's property is sent: its style, whether its arrays and objects
/// explode, and whether reserved characters are sent as they are.
typedef FieldEncoding = (String style, bool explode, bool allowReserved);

/// A part of a path: text, or a parameter.
final class const PathPart(
  /// The text, when it is text.
  final String text, {

  /// The parameter, when it is one.
  final ParamIR? param,
});

/// One media type of a body.
final class MediaIR(
  /// The media type as documented.
  final String mediaType,

  /// How it is read and written.
  final MediaKind kind,

  /// The Dart type of its content.
  final DartType type, {

  /// For a form: the encoding of each property its `encoding` names.
  final Map<String, FieldEncoding> encoding = const {},

  /// For a multipart body: the media type of each property's parts, where
  /// its encoding names one.
  final Map<String, String> partTypes = const {},

  /// For a multipart body that is an array (3.2), whose items are its parts
  /// by position: the media type of each part its `prefixEncoding` names,
  /// by position (`null` where it names none). `null` for any other body.
  final List<String?>? prefixTypes,

  /// For such a body: the media type its `itemEncoding` names for the parts
  /// past [prefixTypes].
  final String? itemType,

  /// For such a body of `multipart/form-data` that is sent: the name of
  /// each part its `prefixEncoding` names, by position.
  final List<String?> prefixNames = const [],

  /// For such a body: the name its `itemEncoding` names for the parts past
  /// [prefixNames].
  final String? itemName,

  /// For a multipart body: the headers its Encoding Objects state for its
  /// parts, in document order (by property or position, then by header);
  /// for one with an `itemSchema`, those of each item (see [StreamType]).
  final List<PartHeaderIR> partHeaders = const [],
}) {
  /// [encoding], [partTypes], [prefixTypes], [itemType], [prefixNames],
  /// [itemName] and [partHeaders] as one value: media types of one kind and
  /// type that are encoded alike are one body.
  String get encodingKey => jsonEncode([
    for (final key in {...encoding.keys, ...partTypes.keys}.toList()..sort())
      [key, '${encoding[key]}', '${partTypes[key]}'],
    if (prefixTypes != null) [prefixTypes, itemType, prefixNames, itemName],
    for (final h in partHeaders) h.key,
  ]);

  /// Whether it is a range (`*/*`, `image/*`).
  bool get isRange => essence(mediaType).contains('*');

  /// The content type to send where the call names none: the media type,
  /// or for a range the one it stands for (`application/json` for JSON
  /// under `*/*` or `application/*`, `application/octet-stream` for bytes
  /// there, `text/plain` for `text/*`, `multipart/form-data` for
  /// `multipart/*`); `null` for another range (`image/*`).
  String? get defaultType {
    if (!isRange) return mediaType;
    return switch ((essence(mediaType), kind)) {
      ('*/*' || 'application/*', MediaKind.json) => 'application/json',
      ('*/*' || 'application/*', MediaKind.binary) =>
        'application/octet-stream',
      ('text/*', _) => 'text/plain',
      ('multipart/*', _) => 'multipart/form-data',
      _ => null,
    };
  }
}

/// A request body.
final class BodyIR({
  /// Whether the call must pass it.
  required final bool required,

  /// Its media types, in document order.
  required final List<MediaIR> media,

  /// Its media types by the body, or the variant, each is sent as: those
  /// of one kind and Dart type together, in document order.
  required final List<List<MediaIR>> groups,

  /// The type of the operation's `body`.
  required final DartType type,

  /// Its documentation.
  required final Doc doc,

  /// When there are several [groups]: the sealed class's variant for each.
  final List<VariantDecl> variants = const [],
}) {
  /// Whether the call names the media type to send (`contentType`): the
  /// body, or a variant of it, can be sent as more than one.
  bool get named => groups.any((g) => g.length > 1 || g.first.isRange);

  /// The headers of the parts its multipart bodies are sent with, which the
  /// call passes: but a stream's, which are each item's.
  List<PartHeaderIR> get partHeaders => [
    for (final g in groups)
      if (g.first.type is! StreamType) ...g.first.partHeaders,
  ];
}

/// A header of a documented response.
final class HeaderIR({
  /// Its name, as the document writes it.
  required final String header,

  /// Its getter's name.
  required final String name,

  /// The type of its value.
  required final DartType type,

  /// Whether the response must have it.
  required final bool required,

  /// Whether an object's text is `key=value` parts.
  required final bool explode,

  /// Whether its text is JSON: a JSON media type's content.
  required final bool asJson,

  /// Its documentation.
  required final Doc doc,

  /// Whether its text is percent-encoded: one of OpenAPI 3.0 or 3.1 defined
  /// by `schema`, whose `simple` style is RFC 6570's.
  final bool percentEncoded = false,

  /// The media type of its `content`, where it is defined by one.
  final String? media,
});

/// A header an Encoding Object states for parts of a multipart body: those
/// of its [property] (by their name), of its [position], or, where it names
/// neither, those past its `prefixEncoding` (`itemEncoding`'s); of a body
/// with an `itemSchema`, each item's.
final class PartHeaderIR(
  /// The header: its name, type, style and documentation.
  final HeaderIR header,

  /// Where its Header Object is.
  final String at, {

  /// The property whose parts have it.
  final String? property,

  /// The position of the part that has it.
  final int? position,

  /// Whether it has a value for each part, by its index among those it
  /// applies to (a `List`); else one, for each of them.
  final bool each = false,
}) {
  /// Its Dart name: the operation's field, the result's getter, or the
  /// item's record field.
  String name = '';

  /// Whether the call must pass it: a required header of the one body a
  /// required body is sent as.
  bool required = false;

  /// Its value's type for a part: `null` where the header is not
  /// required.
  DartType get valueType =>
      header.required ? header.type : header.type.asNullable;

  /// The type of the operation's field: its value, or a `List` of one for
  /// each part; `null` where the call need not pass it.
  DartType get fieldType {
    final type = each ? ListType(valueType) : valueType;
    return required ? type : type.asNullable;
  }

  /// The type of the result's getter: its value for each part, or for the
  /// one, which the response may not have.
  DartType get getterType =>
      each ? ListType(valueType) : header.type.asNullable;

  /// What makes two of them alike, for [MediaIR.encodingKey].
  List<Object?> get key => [property, position, each, header.header, at];
}

/// A documented response.
final class ResponseIR({
  /// `200`, `2XX` or `default`.
  required final String status,

  /// The result variant's class name.
  required final String variant,

  /// Its media types.
  required final List<MediaIR> media,

  /// The type of `data`, or `null` when it has no content.
  required final DartType? dataType,

  /// Where its media types are of different types: the variant of the sealed
  /// class [dataType] that each is read as.
  final Map<MediaIR, VariantDecl> variants = const {},

  /// Its description.
  required final Doc doc,

  /// Its headers, in document order, but `Content-Type`.
  final List<HeaderIR> headers = const [],
}) {
  /// Whether it is a documented success (a 2xx code or `2XX`).
  bool get isSuccess => status.startsWith('2');
}

/// An operation.
final class OperationIR({
  /// The method, as sent (`GET`, `COPY`).
  required final String method,

  /// The path template.
  required final String path,

  /// Where it is.
  required final String at,

  /// The name of its method in the extension.
  required final String member,

  /// Its class.
  required final String className,

  /// Its result's sealed class.
  required final String resultName,

  /// Whether the method is safe (an `IgataQueryOperation`).
  required final bool safe,

  /// Its documentation.
  required final Doc doc,

  /// The class of its [servers]' functions; empty where it has none.
  final String serversName = '',
}) {
  /// The sealed class of every variant but the documented 2xx ones: those
  /// `dataOrThrow` throws for.
  String otherName = '';

  /// The variant for undocumented statuses (without `default`), and for
  /// [unexpectedBodiless]; empty where there is none.
  String unexpectedName = '';

  /// The extension on the `Future` of its result, which has the result's
  /// `when`.
  String futureName = '';

  /// The codes HTTP sends without content (204, 205, 304) that the document
  /// does not list, which a range or `default` with content would take.
  final List<int> unexpectedBodiless = [];

  /// The servers that serve it in place of the document's: its own, or
  /// else its path item's.
  final List<ServerIR> servers = [];

  /// The path's parts, before any `?`.
  final List<PathPart> pathParts = [];

  /// The query its path has after `?`, pair by pair as written (encoded).
  final List<(String, String)> pathQuery = [];

  /// Its parameters, in the order the constructor takes them.
  final List<ParamIR> params = [];

  /// Its request body.
  BodyIR? body;

  /// Its responses, in document order.
  final List<ResponseIR> responses = [];

  /// Whether a `default` response is documented.
  bool get hasDefault => responses.any((r) => r.status == 'default');
}

/// A server of the document.
final class ServerIR(
  /// Its member name.
  final String name,

  /// Its URL template.
  final String url,

  /// Its description.
  final String? description,

  /// Its variables: name, Dart name, default (`null` for a name in the URL
  /// that `variables` does not have), allowed values.
  final List<(String, String, String?, List<String>?)> variables,
);
