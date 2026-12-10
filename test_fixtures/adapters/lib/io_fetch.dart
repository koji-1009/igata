// An HttpFetch over dart:io, written by `igata init -a dart_io`. The file is
// yours: edit it as you like.

import 'dart:io';
import 'dart:typed_data';

import 'client.dart';

/// An [HttpFetch] that sends requests with [client].
///
/// The requests need absolute URLs: give the [ApiClient] a `baseUrl`.
HttpFetch ioFetch(HttpClient client) {
  return (request) async {
    final outgoing = await client.openUrl(request.method, request.url);
    // A stream's content-length, where it is known, is among the headers;
    // without it the stream is sent chunked.
    request.headers.forEach(outgoing.headers.set);
    final body = request.body;
    final stream = request.bodyStream;
    if (stream != null) {
      await outgoing.addStream(stream);
    } else if (body != null) {
      outgoing.contentLength = body.length;
      outgoing.add(body);
    }
    final incoming = await outgoing.close();
    final headers = <String, List<String>>{};
    incoming.headers.forEach((name, values) => headers[name] = values);
    if (request.streamResponse) {
      return RawResponse(
        statusCode: incoming.statusCode,
        headers: headers,
        bodyStream: incoming,
      );
    }
    final bytes = BytesBuilder(copy: false);
    await incoming.forEach(bytes.add);
    return RawResponse(
      statusCode: incoming.statusCode,
      headers: headers,
      body: bytes.takeBytes(),
    );
  };
}
