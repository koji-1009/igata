import 'dart:convert';

import 'package:test/test.dart';

import 'api.dart';

/// Every RFC 3986 reserved character, a percent-encoded triple, a lone `%`,
/// a space and a character outside ASCII.
const value = "a/b?c#d[e]&f=g+h;i,j@k:l\$m!n'o(p)q*r%2Fs%zz é";

/// [value] without `%`, which decoding reads as a triple.
const plain = "a/b?c#d[e]&f=g+h;i,j@k:l\$m!n'o(p)q*r é";

/// The body of [request] as UTF-8 text.
String text(IgataRawRequest request) => utf8.decode(request.body!);

void main() {
  test('in 3.2, allowReserved keeps the reserved characters a path, a query '
      'and a form-style cookie may hold', () {
    final request = const GetFilesByPathOperation(
      path: value,
      q: value,
      trail: value,
      crumb: value,
    ).toRawRequest(null);
    expect(
      request.url.toString(),
      // A path keeps all but `/`, `?` and `#`, which OpenAPI does not let a
      // path parameter's value hold, and `[` and `]`, which a path may not;
      // a query keeps all but `#`, `[`, `]`, and `&`, `=` and `+`, which a
      // form reads.
      "/files/a%2Fb%3Fc%23d%5Be%5D&f=g+h;i,j@k:l\$m!n'o(p)q*r%2Fs%25zz%20%C3%A9"
      "?q=a/b?c%23d%5Be%5D%26f%3Dg%2Bh;i,j@k:l\$m!n'o(p)q*r%2Fs%25zz%20%C3%A9",
    );
    expect(
      request.headers['cookie'],
      // A form-style cookie keeps all but `&`, `=`, `;` and `,`, which
      // delimit its pairs and cookies; the cookie style is sent as given.
      "trail=a/b?c#d[e]%26f%3Dg+h%3Bi%2Cj@k:l\$m!n'o(p)q*r%2Fs%25zz%20%C3%A9; "
      'crumb=$value',
    );
  });

  test('a reserved path value that would change the path is not sent', () {
    // A URL reads `%2e` as a dot.
    for (final path in ['%2e', '%2E%2e', '.%2E', '..']) {
      expect(
        () => GetFilesByPathOperation(path: path).toRawRequest(null),
        throwsA(
          isA<IgataPathParameterError>().having(
            (e) => e.parameter,
            'parameter',
            'path',
          ),
        ),
        reason: path,
      );
    }
    // A URL decodes a percent-encoded unreserved character (`%2e` is `.`).
    for (final (path, sent) in [
      ('%2e%2e%2e', '/files/...'),
      ('a/..', '/files/a%2F..'),
    ]) {
      expect(
        GetFilesByPathOperation(path: path).toRawRequest(null).url.toString(),
        sent,
      );
    }
  });

  test("a form's encoding keeps them as a query does", () {
    final request = const PostSearchOperation(
      body: PostSearchRequest(next: value, other: '/&', tags: ['a/b', 'c&d']),
    ).toRawRequest(null);
    expect(
      text(request),
      "next=a/b?c%23d%5Be%5D%26f%3Dg%2Bh;i,j@k:l\$m!n'o(p)q*r%2Fs%25zz%20%C3%A9"
      '&other=%2F%26&tags=a/b,c%26d',
    );
  });

  test('in 3.2, a header is sent and read as it is, its keys too', () {
    const operation = GetLabelsOperation(xLabels: {'a/b': '1%2F2'});
    expect(operation.toRawRequest(null).headers, {'x-labels': 'a/b,1%2F2'});
    final result = operation.decodeResponse(
      IgataRawResponse(
        statusCode: 204,
        headers: const {
          'x-labels': ['a%2Fb=100%, c=d+e'],
        },
      ),
    );
    expect((result as GetLabelsResult204).xLabels, {
      'a%2Fb': '100%',
      'c': 'd+e',
    });
  });

  test('a querystring that is a form is the query, and none where it is left '
      'out', () {
    for (final (operation, sent) in const [
      (
        GetSearchOperation(filter: {'next': '/&', 'other': '/&'}),
        '/search?next=/%26&other=%2F%26',
      ),
      (GetSearchOperation(), '/search'),
    ]) {
      expect(operation.toRawRequest(null).url.toString(), sent);
    }
  });

  test('any other querystring is the text of the query, sent as written', () {
    for (final (selector, sent) in const [
      ('a=1&b=x%2Fy=z&a=', '/find?a=1&b=x%2Fy=z&a='),
      ('', '/find'),
      (null, '/find'),
    ]) {
      expect(
        GetFindOperation(selector: selector).toRawRequest(null).url.toString(),
        sent,
      );
    }
  });

  test('a query parameter whose content is a form is sent as its text, as '
      'any string is', () {
    for (final (operation, sent) in const [
      (
        GetFiltersOperation(filter: {'next': '/&', 'q': 'x y'}),
        '/filters?filter=next%3D%252F%2526%26q%3Dx%2520y',
      ),
      (GetFiltersOperation(), '/filters'),
    ]) {
      expect(operation.toRawRequest(null).url.toString(), sent);
    }
  });
}
