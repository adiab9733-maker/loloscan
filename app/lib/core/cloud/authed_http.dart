import 'package:http/http.dart' as http;

import 'cloud_store.dart';

/// Supplies OAuth access tokens; [refresh] forces a refresh-token exchange.
abstract class TokenSource {
  Future<String> accessToken({bool refresh = false});
}

/// Adds the bearer token, retries once with a refreshed token on 401 and
/// turns a second 401 into [CloudAuthExpired] (the UI then offers re-login).
class AuthedHttp {
  AuthedHttp(this.tokens, {http.Client? client}) : http_ = client ?? http.Client();
  final TokenSource tokens;
  final http.Client http_;

  Future<http.StreamedResponse> send(http.BaseRequest Function() build) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final req = build();
      req.headers['Authorization'] = 'Bearer ${await tokens.accessToken(refresh: attempt > 0)}';
      final res = await http_.send(req);
      if (res.statusCode != 401) return res;
      await res.stream.drain<void>();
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
