import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'token_store.dart';

/// What went wrong, so screens and retries can react differently.
enum ApiErrorKind {
  noInternet, // phone offline or server unreachable
  timeout, // server too slow to answer
  sessionExpired, // 401: login again
  permission, // 403: the user may not do this
  notFound, // 404
  rejected, // server (or app) refused with a readable reason, e.g. validation
  server, // 5xx or anything unexpected
}

/// Error from the Frappe server, with a message we can show to the user.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final ApiErrorKind kind;

  const ApiException(this.message, {this.statusCode, this.kind = ApiErrorKind.rejected});

  /// Turn a Dio failure into a readable, typed error.
  factory ApiException.fromDio(DioException e) {
    final status = e.response?.statusCode;
    final kind = _kindOf(e.type, status);
    final message = _serverMessage(e.response?.data, includeException: kind != ApiErrorKind.server) ??
        _defaultMessages[kind]!;
    return ApiException(message, statusCode: status, kind: kind);
  }

  /// True when the same request may work if sent again.
  bool get isTemporary =>
      kind == ApiErrorKind.noInternet ||
      kind == ApiErrorKind.timeout ||
      const {502, 503, 504}.contains(statusCode);

  static const _defaultMessages = {
    ApiErrorKind.noInternet: 'Cannot reach the server. Check your internet / server URL.',
    ApiErrorKind.timeout: 'The server is taking too long. Please try again.',
    ApiErrorKind.sessionExpired: 'Session expired. Please log in again.',
    ApiErrorKind.permission: "You don't have permission to do this.",
    ApiErrorKind.notFound: 'This record no longer exists.',
    ApiErrorKind.rejected: 'The request was not accepted.',
    ApiErrorKind.server: 'Something went wrong on the server. Please try again.',
  };

  static ApiErrorKind _kindOf(DioExceptionType type, int? status) {
    switch (type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiErrorKind.timeout;
      case DioExceptionType.connectionError:
        return ApiErrorKind.noInternet;
      default:
        return switch (status) {
          401 => ApiErrorKind.sessionExpired,
          403 => ApiErrorKind.permission,
          404 => ApiErrorKind.notFound,
          final code? when code < 500 => ApiErrorKind.rejected,
          _ => ApiErrorKind.server,
        };
    }
  }

  /// Frappe puts the readable error in `_server_messages` (a JSON list of
  /// JSON strings) or in `exception` ("frappe.exceptions.X: message").
  /// `exception` of a 5xx is a Python crash, not a message for users.
  static String? _serverMessage(Object? body, {required bool includeException}) {
    if (body is! Map<String, dynamic>) return null;
    final serverMessages = body['_server_messages'];
    if (serverMessages is String) {
      try {
        final first = jsonDecode((jsonDecode(serverMessages) as List).first as String);
        return _stripHtml(first['message'].toString());
      } catch (_) {
        /* fall through to the next format */
      }
    }
    final exception = body['exception'];
    if (includeException && exception is String) return _stripHtml(exception.split(': ').last);
    return null;
  }

  static String _stripHtml(String text) => text.replaceAll(RegExp(r'<[^>]*>'), '');

  @override
  String toString() => message;
}

/// Talks to the Frappe backend. The ONLY class that knows about HTTP / Dio.
///
/// Frappe has 2 kinds of URLs:
///  - `/api/method/<dotted.python.path>` -> runs a @frappe.whitelist() function
///  - `/api/resource/<DocType>[/<name>]` -> generic list / read / create / update
///
/// Login is OAuth Bearer based: verify_otp returns an access token (1 hour)
/// and a refresh token (15 days, renewed on every refresh). Every request
/// sends the access token; on a 401 [_BearerTokenInterceptor] refreshes once and retries the request.
/// When the refresh token is rejected too, [onSessionExpired] runs.
class ApiClient {
  static const refreshMethod = 'essdee_attendance.api.refresh_access_token';
  static const logoutMethod = 'essdee_attendance.api.logout_mobile_app';

  final Dio dio;
  final TokenStore _tokenStore;
  AuthTokens? _tokens;

  /// Called when the session cannot be refreshed (show the login screen).
  void Function()? onSessionExpired;

  ApiClient(this.dio, {TokenStore? tokenStore})
      : _tokenStore = tokenStore ?? MemoryTokenStore() {
    dio.interceptors.add(_BearerTokenInterceptor(this));
  }

  /// [baseUrl] e.g. http://192.168.1.10:8002 (no trailing slash).
  /// [siteName] is sent as the Host header, needed when one bench serves
  /// many sites (like essdeehr.local) and you connect with an IP address.
  static Future<ApiClient> create({
    required String baseUrl,
    String siteName = '',
  }) async {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Accept': 'application/json',
          if (siteName.isNotEmpty && !kIsWeb) 'Host': siteName,
        },
      ),
    );
    final api = ApiClient(dio, tokenStore: const SecureTokenStore());
    await api.loadTokens();
    return api;
  }

  // ---------------- OAuth tokens ----------------

  bool get hasTokens => _tokens != null;

  /// Read the tokens saved by the last login (call once at startup).
  Future<void> loadTokens() async => _tokens = await _tokenStore.read();

  /// Save tokens after login / refresh. null -> logged out.
  Future<void> saveTokens(AuthTokens? tokens) async {
    _tokens = tokens;
    await _tokenStore.write(tokens);
  }

  /// Logout: revoke the token pair on the server, then forget it here.
  /// Sent without the access token, so an expired one cannot trigger a
  /// refresh that would rotate the refresh token we are revoking.
  Future<void> revokeTokens() async {
    final tokens = _tokens;
    if (tokens == null) return;
    try {
      await _send(() => dio.post(
            '/api/method/$logoutMethod',
            data: {'refresh_token': tokens.refreshToken},
            options: Options(contentType: Headers.jsonContentType, extra: {_skipAuth: true}),
          ));
    } on ApiException catch (e) {
      // Still log out locally; the server token expires on its own.
      debugPrint('Could not revoke tokens on the server: $e');
    } finally {
      await saveTokens(null);
    }
  }

  /// Swap the refresh token for a new pair. false -> keep the original error.
  /// Only a 401/403 answer ends the session; a network error keeps the tokens.
  Future<bool> _refreshTokens(Dio plainDio) async {
    final tokens = _tokens;
    if (tokens == null) return false;
    try {
      final response = await plainDio.post(
        '/api/method/$refreshMethod',
        data: {'refresh_token': tokens.refreshToken},
        options: Options(contentType: Headers.jsonContentType),
      );
      final body = response.data as Map<String, dynamic>;
      await saveTokens(AuthTokens.fromJson(body['message'] as Map<String, dynamic>));
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        await saveTokens(null);
        onSessionExpired?.call();
      }
      return false;
    }
  }

  /// Development login: "api_key:api_secret" of a User. Every call is then
  /// made as that User without OAuth tokens. null -> back to normal login.
  void setApiToken(String? token) {
    if (token == null) {
      dio.options.headers.remove('Authorization');
    } else {
      dio.options.headers['Authorization'] = 'token $token';
    }
  }

  // ---------------- /api/method ----------------

  /// GET a whitelisted method (read-only calls). Returns `response.message`.
  Future<dynamic> get(String method, [Map<String, dynamic>? params]) => _send(
    () => dio.get('/api/method/$method', queryParameters: _encode(params)),
    isRead: true,
  );

  /// POST a whitelisted method (calls that change data). JSON body, so list
  /// and map arguments reach Python as lists and dicts (same as the PWA).
  Future<dynamic> post(String method, [Map<String, dynamic>? params]) => _send(
    () => dio.post(
      '/api/method/$method',
      data: params,
      options: Options(contentType: Headers.jsonContentType),
    ),
  );

  // ---------------- /api/resource ----------------

  /// List documents. [filters] like [["employee", "=", "EMP-001"]].
  /// [start] skips that many rows (paging: start = rows already loaded).
  Future<List<Map<String, dynamic>>> getList(
    String doctype, {
    required List<String> fields,
    List<List<Object?>> filters = const [],
    String? orderBy,
    int start = 0,
    int limit = 100,
  }) async {
    final data = await _send(
      () => dio.get(
        '/api/resource/$doctype',
        queryParameters: {
          'fields': jsonEncode(fields),
          'filters': jsonEncode(filters),
          'order_by': ?orderBy,
          'limit_start': start,
          'limit_page_length': limit,
        },
      ),
      key: 'data',
      isRead: true,
    );
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getDoc(String doctype, String name) async =>
      await _send(() => dio.get('/api/resource/$doctype/$name'), key: 'data', isRead: true)
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> insert(
    String doctype,
    Map<String, dynamic> doc,
  ) async => await _send(
    () => dio.post('/api/resource/$doctype', data: doc),
    key: 'data',
  ) as Map<String, dynamic>;

  Future<Map<String, dynamic>> update(
    String doctype,
    String name,
    Map<String, dynamic> values,
  ) async => await _send(
    () => dio.put('/api/resource/$doctype/$name', data: values),
    key: 'data',
  ) as Map<String, dynamic>;

  /// POST /api/method/upload_file: attach a file to a document (Frappe
  /// "File" DocType). Build [file] with MultipartFile.fromFile / fromBytes.
  /// Returns the file URL, e.g. "/private/files/photo.jpg".
  Future<String> uploadFile({
    required String doctype,
    required String docname,
    required MultipartFile file,
    String? fieldname,
  }) async {
    final form = FormData.fromMap({
      'file': file,
      'doctype': doctype,
      'docname': docname,
      'fieldname': ?fieldname,
      'is_private': 1,
    });
    final saved = await _send(
      () => dio.post('/api/method/upload_file', data: form),
    ) as Map<String, dynamic>;
    return saved['file_url'] as String;
  }

  /// Download a file (e.g. Employee.image "/files/x.jpg") as bytes.
  Future<Uint8List> download(String url) async {
    final response = await _send(
      () => dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      ),
      raw: true,
      isRead: true,
    );
    return Uint8List.fromList(response as List<int>);
  }

  // ---------------- helpers ----------------

  /// Lists / maps must be sent as JSON text (Frappe decodes them).
  static Map<String, dynamic>? _encode(Map<String, dynamic>? params) =>
      params?.map(
        (key, value) => MapEntry(
          key,
          value is List || value is Map ? jsonEncode(value) : value,
        ),
      );

  /// True while the server cannot be reached; the next answer clears it.
  /// Drives the "No connection" banner.
  final ValueNotifier<bool> isOffline = ValueNotifier(false);

  /// Waits before each automatic retry of a read (tests use zero).
  List<Duration> retryDelays = const [Duration(seconds: 1), Duration(seconds: 2)];

  /// Runs the request, returns body[key] (Frappe wraps results in
  /// "message" for methods and "data" for resources), and turns every
  /// failure into an [ApiException].
  ///
  /// [isRead] requests are retried when the failure is temporary (offline,
  /// timeout, 502-504). Writes are never retried: a save that timed out
  /// may still have reached the server, so the user decides.
  Future<dynamic> _send(
    Future<Response<dynamic>> Function() request, {
    String key = 'message',
    bool raw = false,
    bool isRead = false,
  }) async {
    for (var attempt = 0;; attempt++) {
      try {
        final response = await request();
        isOffline.value = false;
        if (raw) return response.data;
        final body = response.data;
        return body is Map<String, dynamic> ? body[key] : body;
      } on DioException catch (e) {
        final error = ApiException.fromDio(e);
        if (!isRead || !error.isTemporary || attempt >= retryDelays.length) {
          isOffline.value = error.kind == ApiErrorKind.noInternet;
          throw error;
        }
        await Future.delayed(retryDelays[attempt]);
      }
    }
  }
}

/// Request option that sends a call without the Bearer token.
const _skipAuth = 'skipAuth';

/// Adds `Authorization: Bearer <access_token>`; on a 401 refreshes once and
/// retries. Queued: when several calls fail together, the first refreshes
/// and the rest just retry with the new token.
class _BearerTokenInterceptor extends QueuedInterceptor {
  final ApiClient api;

  _BearerTokenInterceptor(this.api);

  static String _bearer(AuthTokens tokens) => 'Bearer ${tokens.accessToken}';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final tokens = api._tokens;
    if (tokens != null && options.extra[_skipAuth] != true) {
      options.headers['Authorization'] = _bearer(tokens);
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    final tokens = api._tokens;
    if (err.response?.statusCode != 401 || tokens == null || request.extra[_skipAuth] == true) {
      return handler.next(err);
    }
    // Retry and refresh go through a Dio without this interceptor: a queued
    // interceptor waiting on its own Dio would deadlock.
    final plainDio = Dio(api.dio.options)..httpClientAdapter = api.dio.httpClientAdapter;
    final alreadyRefreshed = request.headers['Authorization'] != _bearer(tokens);
    if (!alreadyRefreshed && !await api._refreshTokens(plainDio)) {
      return handler.next(err);
    }
    request.headers['Authorization'] = _bearer(api._tokens!);
    final body = request.data;
    if (body is FormData) request.data = body.clone(); // a sent FormData cannot be re-sent
    try {
      handler.resolve(await plainDio.fetch(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}
