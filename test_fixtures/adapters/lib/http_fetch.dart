// An IgataHttpFetch over package:http, written by `igata init -a http`. It needs
// `http` in your pubspec.

import 'dart:async';

import 'package:http/http.dart' as http;

import 'client.dart';

/// An [IgataHttpFetch] that sends requests with [client].
///
/// The requests need absolute URLs: give the client a `baseUrl`.
IgataHttpFetch httpFetch(http.Client client) {
  return (request) async {
    final http.BaseRequest outgoing;
    final stream = request.bodyStream;
    if (stream != null) {
      // A stream's content-length, where it is known, is the request's.
      final headers = {...request.headers};
      final length = headers.remove('content-length');
      final streamed = http.StreamedRequest(request.method, request.url)
        ..headers.addAll(headers)
        ..contentLength = length == null ? null : int.parse(length);
      unawaited(stream.pipe(streamed.sink));
      outgoing = streamed;
    } else {
      final whole = http.Request(request.method, request.url)
        ..headers.addAll(request.headers);
      final body = request.body;
      if (body != null) whole.bodyBytes = body;
      outgoing = whole;
    }
    final incoming = await client.send(outgoing);
    // package:http joins the values of a header sent several times, and tells
    // those of set-cookie apart, which hold commas.
    final headers = {
      for (final MapEntry(:key, :value) in incoming.headers.entries)
        key: key == 'set-cookie' ? incoming.headersSplitValues[key]! : [value],
    };
    if (request.streamResponse) {
      return IgataRawResponse(
        statusCode: incoming.statusCode,
        headers: headers,
        bodyStream: incoming.stream,
      );
    }
    return IgataRawResponse(
      statusCode: incoming.statusCode,
      headers: headers,
      body: await incoming.stream.toBytes(),
    );
  };
}
