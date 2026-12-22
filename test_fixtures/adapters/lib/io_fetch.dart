// An IgataHttpFetch over dart:io, written by `igata init -a dart_io`.

import 'dart:io';
import 'dart:typed_data';

import 'client.dart';

/// An [IgataHttpFetch] that sends requests with [client].
///
/// The requests need absolute URLs: give the client a `baseUrl`.
IgataHttpFetch ioFetch(HttpClient client) {
  return (request) async {
    final outgoing = await client.openUrl(request.method, request.url);
    try {
      // A stream's content-length, where it is known, is among the headers;
      // without it the stream is sent chunked.
      request.headers.forEach(outgoing.headers.set);
    } catch (_) {
      // A header that cannot be sent: the connection is not left open.
      outgoing.abort();
      rethrow;
    }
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
      return IgataRawResponse(
        statusCode: incoming.statusCode,
        headers: headers,
        bodyStream: incoming,
      );
    }
    final bytes = BytesBuilder(copy: false);
    await incoming.forEach(bytes.add);
    return IgataRawResponse(
      statusCode: incoming.statusCode,
      headers: headers,
      body: bytes.takeBytes(),
    );
  };
}
