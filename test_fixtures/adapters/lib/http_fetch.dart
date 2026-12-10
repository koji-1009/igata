// An HttpFetch over package:http, written by `igata init -a http`. The file
// is yours: edit it as you like. It needs `http` in your pubspec.

import 'dart:async';

import 'package:http/http.dart' as http;

import 'client.dart';

/// An [HttpFetch] that sends requests with [client].
///
/// The requests need absolute URLs: give the [ApiClient] a `baseUrl`.
HttpFetch httpFetch(http.Client client) {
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
    // package:http joins the values of a header sent several times.
    final headers = {
      for (final entry in incoming.headers.entries) entry.key: [entry.value],
    };
    if (request.streamResponse) {
      return RawResponse(
        statusCode: incoming.statusCode,
        headers: headers,
        bodyStream: incoming.stream,
      );
    }
    return RawResponse(
      statusCode: incoming.statusCode,
      headers: headers,
      body: await incoming.stream.toBytes(),
    );
  };
}
