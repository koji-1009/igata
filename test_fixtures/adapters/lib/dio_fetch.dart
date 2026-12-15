// An IgataHttpFetch over package:dio, written by `igata init -a dio`. It needs
// `dio` in your pubspec.

import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'client.dart';

/// An [IgataHttpFetch] that sends requests with [dio].
///
/// A client without a `baseUrl` sends relative URLs, which [dio] appends to
/// its own `BaseOptions.baseUrl`. Every status is returned as a response:
/// the operations decode the documented ones. A [CancelToken] the client
/// passes as the request's context (`withContext`) cancels the request.
IgataHttpFetch dioFetch(Dio dio) {
  return (request) async {
    final response = await dio.requestUri<Object?>(
      request.url,
      // dio reads a stream's content-length from the headers.
      data: request.bodyStream ?? request.body,
      cancelToken: switch (request.context) {
        final CancelToken token => token,
        _ => null,
      },
      options: Options(
        method: request.method,
        headers: request.headers,
        responseType:
            request.streamResponse ? ResponseType.stream : ResponseType.bytes,
        validateStatus: (_) => true,
      ),
    );
    final data = response.data;
    return IgataRawResponse(
      statusCode: response.statusCode ?? 0,
      headers: response.headers.map,
      body: switch (data) {
        Uint8List() => data,
        List<int>() => Uint8List.fromList(data),
        _ => null,
      },
      bodyStream: data is ResponseBody ? data.stream : null,
    );
  };
}
