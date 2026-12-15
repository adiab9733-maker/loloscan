import 'dart:convert';
import 'package:http/http.dart' as http;

import 'cloud_store.dart';

/// Supplies OAuth access tokens; [refresh] forces a refresh-token exchange.
abstract class TokenSource {
  Future<String> accessToken({bool refresh = false});
}

/// Adds the bearer token, retries once with a refreshed token on 401 and
/// turns a second 401 into [CloudAuthExpired] (the UI then offers re-login).
class AuthedHttp {
  AuthedHttp(this.tokens, {http.Client? client, this.authFailure}) : http_ = client ?? http.Client();
  final TokenSource tokens;
  final http.Client http_;

  /// For APIs that report a rejected token with another status than 401
  /// (Supabase Storage answers 400 with `"statusCode":"403"` and "jwt
  /// expired"). Only consulted for 400/403 responses.
  final bool Function(String body)? authFailure;

  Future<http.StreamedResponse> send(http.BaseRequest Function() build) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final req = build();
      req.headers['Authorization'] = 'Bearer ${await tokens.accessToken(refresh: attempt > 0)}';
      final res = await http_.send(req);
      if (res.statusCode == 401) {
        await res.stream.drain<void>();
        continue;
      }
      if (authFailure != null && (res.statusCode == 400 || res.statusCode == 403)) {
        final body = await res.stream.toBytes();
        if (authFailure!(utf8.decode(body, allowMalformed: true))) continue;
        return http.StreamedResponse(Stream.value(body), res.statusCode,
            headers: res.headers, reasonPhrase: res.reasonPhrase, request: res.request, contentLength: body.length);
      }
      return res;
    }
    throw const CloudAuthExpired('token rejected after refresh');
  }

  Future<http.Response> call(String method, Uri uri,
      {Map<String, String> headers = const {}, List<int>? body}) async {
    final res = await send(() {
      final r = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) r.bodyBytes = body;
      return r;
    });
    return http.Response.fromStream(res);
  }
}
