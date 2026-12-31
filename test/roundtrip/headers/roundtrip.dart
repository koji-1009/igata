import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'api.dart';

/// The 200 variant of a response with [headers] (and `X-Done: true` unless
/// [headers] say otherwise).
ListItemsResult200 items(Map<String, List<String>> headers) {
  final result = const ListItemsOperation().decodeResponse(
    IgataRawResponse(
      statusCode: 200,
      headers: {
        'content-type': ['application/json'],
        'x-done': ['true'],
        ...headers,
      },
      body: Uint8List.fromList(utf8.encode('[]')),
    ),
  );
  return result as ListItemsResult200;
}

/// Matches the [IgataResponseHeaderException] for [header] with [message].
Matcher headerException(String header, String message) => throwsA(
  isA<IgataResponseHeaderException>()
      .having((e) => e.header, 'header', header)
      .having((e) => e.message, 'message', message)
      .having((e) => e.response.statusCode, 'response', 200),
);

void main() {
  test('a scalar is the value its text writes', () {
    final result = items({
      'X-Rate-Limit': ['42'],
      'X-Ratio': ['1.5'],
      'X-Done': ['false'],
      'X-Request-Id': ['abc'],
    });
    expect(result.xRateLimit, 42);
    expect(result.xRatio, 1.5);
    // Required, it is not nullable.
    final bool done = result.xDone;
    expect(done, isFalse);
    expect(result.xRequestId, 'abc');
    expect(items({}).xDone, isTrue);
  });

  test('in 3.1, each part is percent-decoded, as RFC 6570 encodes it', () {
    final result = items({
      'X-Request-Id': ['a%20b%2Cc+d'],
      'X-Ids': ['1,%32'],
      'X-Color-Exploded': ['R=1%30%30, %47=200, B=150'],
      'X-Tagged': ['id,1,tags,%5B%22a%22%2C%22b%2Cc%22%5D'],
    });
    expect(result.xRequestId, 'a b,c+d');
    expect(result.xIds, [1, 2]);
    expect(result.xColorExploded, const Color(r: 100, g: 200, b: 150));
    expect(result.xTagged!.tags, ['a', 'b,c']);
    expect(
      () => items({
        'X-Request-Id': ['a%zz'],
      }).xRequestId,
      headerException('X-Request-Id', r'$: not percent-encoded'),
    );
    // Malformed UTF-8 is replaced.
    expect(
      items({
        'X-Request-Id': ['caf%E9'],
      }).xRequestId,
      'caf\u{fffd}',
    );
  });

  test('a header not sent is null, or throws where it is required', () {
    final result = items({});
    expect(result.xRateLimit, isNull);
    expect(result.xIds, isNull);
    expect(result.xColor, isNull);
    expect(
      () => items({'X-Done': []}).xDone,
      headerException('X-Done', 'missing'),
    );
  });

  test('an array is its parts between commas', () {
    expect(
      items({
        'X-Ids': ['1, 2,3'],
      }).xIds,
      [1, 2, 3],
    );
    expect(
      items({
        'X-Ids': ['1', '2'],
      }).xIds,
      [1, 2],
    );
    for (final empty in ['', ' ']) {
      expect(
        items({
          'X-Ids': [empty],
        }).xIds,
        isEmpty,
      );
    }
    expect(
      items({
        'X-Names': ['a, b ,c '],
      }).xNames,
      ['a', 'b', 'c'],
    );
    // A quoted string is no JSON of an array or object: its comma splits.
    expect(
      items({
        'X-Names': ['"a, b", c'],
      }).xNames,
      ['"a', 'b"', 'c'],
    );
    expect(
      items({
        'X-Matrix': ['[1,2], [3]'],
      }).xMatrix,
      [
        [1, 2],
        [3],
      ],
    );
    expect(
      items({
        'X-Pair': ['7,seven'],
      }).xPair,
      const ListItemsResponse200XPair(7, 'seven'),
    );
  });

  test(
    "an object is its keys and values, each read by its property's type",
    () {
      const color = Color(r: 100, g: 200, b: 150);
      expect(
        items({
          'X-Color': ['R,100,G,200,B,150'],
        }).xColor,
        color,
      );
      expect(
        items({
          'X-Color-Exploded': ['R=100, G=200, B=150'],
        }).xColorExploded,
        color,
      );
      final tagged = items({
        'X-Tagged': [
          r'id,1,tags,["a","b,c","d\",e"],meta,{"x":1,"y":2},extra,true',
        ],
      }).xTagged!;
      expect(tagged.id, 1);
      expect(tagged.tags, ['a', 'b,c', 'd",e']);
      expect(tagged.meta, {'x': 1, 'y': 2});
      expect(tagged.additionalProperties, {'extra': true});
      // A bracket in a string closes no array.
      expect(
        items({
          'X-Tagged': ['tags,["a]","b"],id,1'],
        }).xTagged,
        const Tagged(id: 1, tags: ['a]', 'b']),
      );
      expect(
        items({
          'X-Counts': ['a=1,b=2'],
        }).xCounts,
        {'a': 1, 'b': 2},
      );
      expect(
        items({
          'X-Counts': [''],
        }).xCounts,
        isEmpty,
      );
    },
  );

  test('Set-Cookie, whose values hold commas, is its values, one a line', () {
    const lang = 'lang=en-US; Expires=Wed, 09 Jun 2021 10:18:14 GMT';
    const foo = 'foo=bar; Expires=Wed, 09 Jun 2021 10:18:14 GMT; Path=/';
    IgataRawResponse cookies(List<String> values) =>
        IgataRawResponse(statusCode: 204, headers: {'Set-Cookie': values});
    List<String>? list(List<String> values) =>
        (const GetSessionOperation().decodeResponse(
          cookies(values),
        ) as GetSessionResult204).setCookie;
    expect(list([lang, foo]), [lang, foo]);
    expect(list([lang]), [lang]);
    expect(list(['']), isEmpty);
    final started = const StartSessionOperation().decodeResponse(
      cookies([lang, foo]),
    ) as StartSessionResult204;
    expect(
      started.setCookie,
      const StartSessionResponse204SetCookie(
        lang: 'en-US; Expires=Wed, 09 Jun 2021 10:18:14 GMT',
        foo: 'bar; Expires=Wed, 09 Jun 2021 10:18:14 GMT; Path=/',
      ),
    );
    // A cookie's name and value are trimmed, as RFC 6265 reads them.
    expect(
      (const StartSessionOperation().decodeResponse(
        cookies(['lang = en-US; Path=/']),
      ) as StartSessionResult204).setCookie,
      const StartSessionResponse204SetCookie(lang: 'en-US; Path=/'),
    );
    final ended = const EndSessionOperation().decodeResponse(
      cookies([lang, foo]),
    ) as EndSessionResult204;
    expect(ended.setCookie, '$lang\n$foo');
  });

  test("an enum's value is read as its values are", () {
    final result = items({
      'X-Mode': ['slow'],
      'X-Level': ['2'],
      'X-Flag': ['true'],
      'X-Scale': ['0.5'],
    });
    expect(result.xMode, ListItemsResponse200XMode.slow);
    expect(result.xLevel, ListItemsResponse200XLevel.$2);
    expect(result.xFlag, ListItemsResponse200XFlag.true$);
    expect(result.xScale, ListItemsResponse200XScale.$0_5);
  });

  test("a union's value and Object?'s are the text", () {
    final result = items({
      'X-Either': ['5'],
      'X-Any': ['5'],
    });
    expect(result.xEither, const IntOrStringString('5'));
    expect(result.xAny, '5');
  });

  test("content is read as JSON where its media type is JSON's", () {
    final result = items({
      'X-Data': ['{"R": 1, "G": 2, "B": 3}'],
      'X-Note': ['12'],
      'X-Raw': ['[1, "a"]'],
    });
    expect(result.xData, const Color(r: 1, g: 2, b: 3));
    expect(result.xNote, '12');
    expect(result.xRaw, [1, 'a']);
  });

  test(
    'a text its type does not admit throws IgataResponseHeaderException',
    () {
      for (final text in ['many', 'true', '"5"']) {
        expect(
          () => items({
            'X-Rate-Limit': [text],
          }).xRateLimit,
          headerException(
            'X-Rate-Limit',
            r'$: expected an integer, got a string',
          ),
        );
      }
      for (final text in ['yes', '1']) {
        expect(
          () => items({
            'X-Done': [text],
          }).xDone,
          headerException('X-Done', r'$: expected a boolean, got a string'),
        );
      }
      for (final text in ['1,x', '1,"2"', '1,"2,3"']) {
        expect(
          () => items({
            'X-Ids': [text],
          }).xIds,
          headerException('X-Ids', r'$[1]: expected an integer, got a string'),
        );
      }
      expect(
        () => items({
          'X-Color': ['R,1,G'],
        }).xColor,
        headerException('X-Color', r'$: expected keys and values'),
      );
      expect(
        () => items({
          'X-Color-Exploded': ['R=1,G'],
        }).xColorExploded,
        headerException('X-Color-Exploded', r'$: expected key=value pairs'),
      );
      expect(
        () => items({
          'X-Data': ['nope'],
        }).xData,
        headerException('X-Data', r'$: not JSON'),
      );
      expect(
        () => items({
          'X-Matrix': ['[1'],
        }).xMatrix,
        headerException('X-Matrix', r'$: not JSON'),
      );
      expect(
        () => items({
          'X-Mode': ['medium'],
        }).xMode,
        headerException(
          'X-Mode',
          r'$: expected one of "fast", "slow", got a string',
        ),
      );
    },
  );

  test('IgataResponseHeaderException says the status and the header', () {
    try {
      items({
        'X-Rate-Limit': ['many'],
      }).xRateLimit;
      fail('read');
    } on IgataResponseHeaderException catch (e) {
      expect(e.cause, isA<FormatException>());
      expect(
        '$e',
        r'IgataResponseHeaderException (status 200, X-Rate-Limit): $: expected an '
            'integer, got a string',
      );
    }
  });
}
