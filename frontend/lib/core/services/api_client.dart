import 'dart:convert';
import 'dart:math' show Random;
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';
import '../utils/api_fields.dart';
import '../utils/exact_json.dart';
import 'http_client_factory.dart'
    if (dart.library.js_interop) 'http_client_factory_web.dart'
    if (dart.library.html) 'http_client_factory_web.dart';

class ApiClient {
  final http.Client _client;
  String? _authToken;

  /// Callback triggered when server returns HTTP 401 Unauthorized (session expired or token invalid).
  void Function()? onUnauthorized;

  /// CSRF bootstrap (`/auth/csrf` + `X-XSRF-TOKEN`) for unauthenticated writes.
  /// On by default when no HTTP client is injected (all production wiring);
  /// off for injected clients unless explicitly enabled (tests, live probes).
  final bool _csrfEnabled;

  /// Manual cookie jar. Native only: browsers manage cookies themselves
  /// (`withCredentials`) and forbid setting the Cookie header.
  final bool _manualCookies;
  final String? _csrfUrlOverride;
  final Map<String, String> _cookies = {};
  String? _csrfToken;
  String _csrfHeaderName = 'X-XSRF-TOKEN';

  /// Incremented on every credential change. A response that was requested
  /// under an older generation is discarded and never stores state.
  int _generation = 0;

  ApiClient({
    http.Client? client,
    bool? manageSession,
    bool? manualCookies,
    String? csrfUrl,
  }) : _client = client ?? createHttpClient(),
       _csrfEnabled = manageSession ?? (client == null),
       _manualCookies =
           (manageSession ?? (client == null)) && (manualCookies ?? !kIsWeb),
       _csrfUrlOverride = csrfUrl;

  @visibleForTesting
  bool get csrfEnabled => _csrfEnabled;
  @visibleForTesting
  bool get manualCookies => _manualCookies;

  String get _csrfUrl =>
      _csrfUrlOverride ?? '${ApiConstants.baseUrl}/auth/csrf';

  /// Cookies belong to the API origin only.
  bool _sameOrigin(Uri uri) {
    final a = _originKey(uri);
    return a != null && a == _originKey(Uri.parse(_csrfUrl));
  }

  /// scheme + host + effective port (default 80/443 filled in). Only absolute
  /// http(s) URLs with a host have an origin; anything else is "no origin" and
  /// never matches. (`Uri.origin` throws for such URLs, so it is not used.)
  static String? _originKey(Uri u) {
    final scheme = u.scheme.toLowerCase();
    if ((scheme != 'http' && scheme != 'https') || u.host.isEmpty) return null;
    return '$scheme://${u.host.toLowerCase()}:${u.port}';
  }

  /// Set or clear the active session bearer token. Every call starts a new
  /// authentication generation. Clearing the credential (logout, 401) also
  /// drops the cookie jar and CSRF token.
  void setAuthToken(String? token) {
    _generation++;
    _authToken = token;
    _csrfToken = null;
    if (token == null || token.isEmpty) _cookies.clear();
  }

  String? get authToken => _authToken;

  bool get _hasBearer => _authToken != null && _authToken!.isNotEmpty;

  /// The only unauthenticated mutations: they never carry a Bearer token and
  /// always carry CSRF.
  static bool _isAuthBootstrap(Uri uri) {
    final p = uri.path;
    return p.endsWith('/auth/login') || p.endsWith('/auth/register');
  }

  /// Parses comma-joined Set-Cookie header(s). A boundary is a comma followed
  /// by `name=`; `Expires=Wed, 21 Oct ...` has none. Values are never logged.
  void _captureCookies(http.BaseResponse r, Uri uri) {
    if (!_manualCookies || !_sameOrigin(uri)) return;
    final raw = r.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return;
    var changed = false;
    for (final cookie in raw.split(RegExp(r',\s*(?=[^=;,\s]+=)'))) {
      final parts = cookie.split(';');
      final eq = parts.first.indexOf('=');
      if (eq <= 0) continue;
      final name = parts.first.substring(0, eq).trim();
      final value = parts.first.substring(eq + 1).trim();
      final expired = parts.skip(1).any((a) {
        final t = a.trim().toLowerCase();
        if (!t.startsWith('max-age=')) return false;
        final n = int.tryParse(t.substring(8));
        return n != null && n <= 0;
      });
      if (value.isEmpty || expired) {
        changed |= _cookies.remove(name) != null;
      } else if (_cookies[name] != value) {
        _cookies[name] = value;
        changed = true;
      }
    }
    // A new session invalidates the CSRF token bound to the old one.
    if (changed) _csrfToken = null;
  }

  Map<String, String> _buildHeaders(
    Uri uri, {
    Map<String, String>? extra,
    bool withBearer = true,
  }) {
    final headers = <String, String>{'Accept': 'application/json'};
    if (withBearer && _hasBearer) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    if (_manualCookies && _cookies.isNotEmpty && _sameOrigin(uri)) {
      headers['Cookie'] = _cookies.entries
          .map((e) => '${e.key}=${e.value}')
          .join('; ');
    }
    if (extra != null) headers.addAll(extra);
    return headers;
  }

  /// Single-flight: concurrent bootstraps in one generation share one fetch, so
  /// the cookie and token always come from the same response.
  Future<void>? _csrfInFlight;
  int _csrfInFlightGeneration = -1;

  Future<void> _ensureCsrf(int generation) {
    if (_csrfToken != null) return Future.value();
    if (_csrfInFlight != null && _csrfInFlightGeneration == generation) {
      return _csrfInFlight!;
    }
    final f = _fetchCsrf(generation);
    _csrfInFlight = f;
    _csrfInFlightGeneration = generation;
    f.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_csrfInFlight, f)) _csrfInFlight = null;
    });
    return f;
  }

  Future<void> _fetchCsrf(int generation) async {
    final uri = Uri.parse(_csrfUrl);
    // Same transport policy as every session-managed request: no redirects.
    final res = await _sendNoRedirect(
      'GET',
      uri,
      _buildHeaders(uri, withBearer: false),
      null,
    ).timeout(ApiConstants.timeout);
    if (generation != _generation) throw StateError('Account changed');
    // Credentials are accepted only from a successful, valid response: a 3xx
    // (never followed) or any non-2xx is rejected before cookies or the token
    // are imported.
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('API Error [${res.statusCode}]: CSRF bootstrap failed');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    final token = decoded is Map ? decoded['token'] : null;
    if (token is! String || token.isEmpty) {
      throw Exception('API Error [csrf]: CSRF bootstrap response is invalid');
    }
    final headerName = decoded['headerName'];
    _captureCookies(res, uri); // may clear the cached token; assigned below
    _csrfToken = token;
    if (headerName is String && headerName.isNotEmpty) {
      _csrfHeaderName = headerName;
    }
  }

  /// Runs one request exactly once. There is no automatic replay: the backend
  /// has no stable CSRF error body, so a 403 cannot be told apart from a
  /// business/permission 403. After a 403 on an unauthenticated write the CSRF
  /// token and cookies are cleared so the NEXT user-initiated attempt starts a
  /// fresh session; the error is returned to the caller unchanged.
  Future<dynamic> _send(
    String method,
    Uri uri,
    Duration timeout, {
    Map<String, dynamic>? body,
    bool json = false,
    bool financial = false,
  }) async {
    // Origin confinement (before any CSRF fetch or credential attachment): a
    // session-managed client only talks to its configured API origin.
    if (_csrfEnabled && !_sameOrigin(uri)) {
      throw Exception(
        'API Error [origin]: request target is outside the configured API origin',
      );
    }
    final generation = _generation;
    final bootstrap = _isAuthBootstrap(uri);
    final needsCsrf =
        _csrfEnabled && method != 'GET' && (bootstrap || !_hasBearer);
    final extra = <String, String>{
      if (json) 'Content-Type': 'application/json',
    };
    if (needsCsrf) {
      await _ensureCsrf(generation);
      if (generation != _generation) throw StateError('Account changed');
      if (_csrfToken != null) extra[_csrfHeaderName] = _csrfToken!;
    }
    final headers = _buildHeaders(
      uri,
      extra: extra,
      withBearer: !(needsCsrf && bootstrap),
    );
    final payload = body != null ? jsonEncode(body) : null;
    // Session-managed clients never auto-follow redirects: IOClient would
    // forward managed headers (e.g. X-XSRF-TOKEN) to the redirect target, which
    // may be another origin. A 3xx surfaces as an API error instead.
    final Future<http.Response> pending = _csrfEnabled
        ? _sendNoRedirect(method, uri, headers, payload)
        : switch (method) {
            'POST' => _client.post(uri, headers: headers, body: payload),
            'PUT' => _client.put(uri, headers: headers, body: payload),
            'PATCH' => _client.patch(uri, headers: headers, body: payload),
            'DELETE' => _client.delete(uri, headers: headers),
            _ => _client.get(uri, headers: headers),
          };
    final res = await pending.timeout(timeout);
    if (generation != _generation) throw StateError('Account changed');
    _captureCookies(res, uri);
    if (needsCsrf && res.statusCode == 403) {
      _csrfToken = null;
      _cookies.clear();
    }
    return _handleResponse(res, financial: financial, write: method != 'GET');
  }

  Future<http.Response> _sendNoRedirect(
    String method,
    Uri uri,
    Map<String, String> headers,
    String? payload,
  ) async {
    final req = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    if (payload != null) req.body = payload;
    return http.Response.fromStream(await _client.send(req));
  }

  /// Check if the backend is reachable
  Future<bool> isBackendAvailable() async {
    try {
      final uri = Uri.parse(ApiConstants.health);
      // Carries no credentials and imports no state; session-managed clients
      // still apply the origin and no-redirect policy for consistency.
      if (_csrfEnabled && !_sameOrigin(uri)) return false;
      final response =
          await (_csrfEnabled
                  ? _sendNoRedirect('GET', uri, const {}, null)
                  : _client.get(uri))
              .timeout(const Duration(seconds: 2));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// GET request
  ///
  /// [financial] opts into the strict response boundary (see [_handleResponse]).
  Future<dynamic> get(
    String url, {
    Map<String, String>? queryParams,
    bool financial = false,
  }) {
    Uri uri = Uri.parse(url);
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }
    return _send('GET', uri, ApiConstants.timeout, financial: financial);
  }

  /// POST request with optional custom timeout (overrides ApiConstants.timeout)
  Future<dynamic> post(
    String url, {
    Map<String, dynamic>? body,
    Duration? timeout,
    bool financial = false,
  }) => _send(
    'POST',
    Uri.parse(url),
    timeout ?? ApiConstants.timeout,
    body: body,
    json: true,
    financial: financial,
  );

  /// PUT request
  Future<dynamic> put(
    String url, {
    Map<String, dynamic>? body,
    bool financial = false,
  }) => _send(
    'PUT',
    Uri.parse(url),
    ApiConstants.timeout,
    body: body,
    json: true,
    financial: financial,
  );

  /// PATCH request
  Future<dynamic> patch(
    String url, {
    Map<String, dynamic>? body,
    bool financial = false,
  }) => _send(
    'PATCH',
    Uri.parse(url),
    ApiConstants.timeout,
    body: body,
    json: true,
    financial: financial,
  );

  /// DELETE request
  Future<dynamic> delete(String url) =>
      _send('DELETE', Uri.parse(url), ApiConstants.timeout);

  /// `multipart/form-data` POST with ONE file part (avatar upload).
  ///
  /// Same transport policy as every other write: origin confinement, no
  /// redirect following, CSRF header for a Bearer-less (cookie) session only,
  /// Bearer otherwise, authentication-generation fence, one send and no replay.
  /// The body is built here so that the only `Content-Type` header is the
  /// `multipart/form-data` one carrying its boundary (never `application/json`).
  /// A 2xx is decoded strictly (a write whose answer cannot be read is an
  /// unknown outcome); error text/401 handling is unchanged.
  Future<dynamic> postMultipart(
    String url, {
    required String field,
    required List<int> bytes,
    required String filename,
    required String contentType,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final uri = Uri.parse(url);
    if (_csrfEnabled && !_sameOrigin(uri)) {
      throw Exception(
        'API Error [origin]: request target is outside the configured API origin',
      );
    }
    final generation = _generation;
    final needsCsrf = _csrfEnabled && !_hasBearer;
    final extra = <String, String>{};
    if (needsCsrf) {
      await _ensureCsrf(generation);
      if (generation != _generation) throw StateError('Account changed');
      if (_csrfToken != null) extra[_csrfHeaderName] = _csrfToken!;
    }
    final boundary = '----bbupload${_boundaryToken()}';
    final safeName = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final safeField = field.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final safeType = contentType.replaceAll(RegExp(r'[^A-Za-z0-9./+-]'), '');
    final head = utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="$safeField"; filename="$safeName"\r\n'
      'Content-Type: $safeType\r\n\r\n',
    );
    final tail = utf8.encode('\r\n--$boundary--\r\n');
    final body = BytesBuilder(copy: false)
      ..add(head)
      ..add(bytes)
      ..add(tail);
    extra['Content-Type'] = 'multipart/form-data; boundary=$boundary';
    final req = http.Request('POST', uri)
      ..followRedirects = false
      ..headers.addAll(_buildHeaders(uri, extra: extra))
      ..bodyBytes = body.takeBytes();
    final res = await http.Response.fromStream(
      await _client.send(req),
    ).timeout(timeout);
    if (generation != _generation) throw StateError('Account changed');
    _captureCookies(res, uri);
    if (needsCsrf && res.statusCode == 403) {
      _csrfToken = null;
      _cookies.clear();
    }
    return _handleResponse(res, financial: true, write: true);
  }

  static String _boundaryToken() {
    final r = Random.secure();
    return List.generate(
      24,
      (_) => r.nextInt(16).toRadixString(16),
    ).join();
  }

  /// Interprets a response. For an ordinary call a 2xx body is `jsonDecode`d
  /// (empty body -> null). For a [financial] call (opt-in, authoritative money
  /// and identity responses) a 2xx is handled strictly, and only AFTER the
  /// status/credential/generation handling above:
  ///  * 204 is the documented absence: null.
  ///  * any other 2xx with an empty body, a JSON null, or a body that is not valid JSON, is an
  ///    [ApiDataException] (an unknown outcome when [write]), never null/absence;
  ///  * the body is decoded with [ExactJson], so a number a normal decoder would
  ///    normalize (decimal/exponent tokens such as `40000.0`, `1e3`,
  ///    `9007199254740990.5`, or integers beyond 2^53-1) stays an
  ///    [InexactJsonNumber] that exact-integer readers reject. This matters on
  ///    Flutter Web, where every JSON number is a JavaScript double.
  /// Non-2xx handling, 401 callback and error text are unchanged for both modes.
  dynamic _handleResponse(
    http.Response response, {
    bool financial = false,
    bool write = false,
  }) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (!financial) {
        if (response.body.isEmpty) return null;
        return jsonDecode(utf8.decode(response.bodyBytes));
      }
      if (response.statusCode == 204) return null;
      final String text;
      try {
        text = utf8.decode(response.bodyBytes);
      } on FormatException {
        throw ApiDataException(
          'response body is not valid UTF-8',
          writeOutcomeUnknown: write,
          statusCode: response.statusCode,
        );
      }
      if (text.trim().isEmpty) {
        throw ApiDataException(
          'empty response body',
          writeOutcomeUnknown: write,
          statusCode: response.statusCode,
        );
      }
      final Object? decoded;
      try {
        decoded = ExactJson.decode(text);
      } on FormatException {
        throw ApiDataException(
          'response is not valid JSON',
          writeOutcomeUnknown: write,
          statusCode: response.statusCode,
        );
      }
      // Absence is only a 204; a literal JSON null in a 200/201 is malformed.
      if (decoded == null) {
        throw ApiDataException(
          'response body is null',
          writeOutcomeUnknown: write,
          statusCode: response.statusCode,
        );
      }
      return decoded;
    } else if (response.statusCode == 401) {
      onUnauthorized?.call();
      throw Exception(
        'API Error [401]: Phiên đăng nhập đã hết hạn hoặc không hợp lệ.',
      );
    } else {
      throw Exception('API Error [${response.statusCode}]: ${response.body}');
    }
  }
}
