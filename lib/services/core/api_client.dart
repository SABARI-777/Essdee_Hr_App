import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'app_device.dart';
import 'token_store.dart';

/// What went wrong, so screens and retries can react differently.
enum ApiErrorKind {
  noInternet, // phone offline or server unreachable
  timeout,
  sessionExpired,
  permission,
  notFound,
  rejected, // server (or app) refused with a readable reason, e.g. validation
  server, // 5xx or anything unexpected
  updateRequired, // this app version is older than the server allows
  deviceInactive, // HR made this phone inactive, or the employee logged in on another phone
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final ApiErrorKind kind;

  const ApiException(this.message, {this.statusCode, this.kind = ApiErrorKind.rejected});

  factory ApiException.fromDio(DioException e) {
    final status = e.response?.statusCode;
    final body = e.response?.data;
    final kind = body is Map<String, dynamic> && body['exc_type'] == 'DeviceInactiveError'
        ? ApiErrorKind.deviceInactive
        : _kindOf(e.type, status);
    final message = _serverMessage(body, includeException: kind != ApiErrorKind.server) ??
        _defaultMessages[kind]!;
    return ApiException(message, statusCode: status, kind: kind);
  }

  /// Temporary and fast to fail, so a quick retry is cheap. A timeout is not: it already waited
  /// its full time (3 tries of a 30 s wait spun ~90 s), so it is shown at once instead.
  bool get isWorthRetrying => kind == ApiErrorKind.noInternet || const {502, 503, 504}.contains(statusCode);

  static const _defaultMessages = {
    ApiErrorKind.noInternet: 'Cannot reach the server. Check your internet / server URL.',
    ApiErrorKind.timeout: 'The server is taking too long. Please try again.',
    ApiErrorKind.sessionExpired: 'Session expired. Please log in again.',
    ApiErrorKind.permission: "You don't have permission to do this.",
    ApiErrorKind.notFound: 'This record no longer exists.',
    ApiErrorKind.rejected: 'The request was not accepted.',
    ApiErrorKind.server: 'Something went wrong on the server. Please try again.',
    ApiErrorKind.updateRequired: 'Please update the app to continue.',
    ApiErrorKind.deviceInactive: 'This phone was logged out. Please log in again.',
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
          426 => ApiErrorKind.updateRequired,
          403 => ApiErrorKind.permission,
          404 => ApiErrorKind.notFound,
          final code? when code < 500 => ApiErrorKind.rejected,
          _ => ApiErrorKind.server,
        };
    }
  }

  /// Frappe puts the message in `_server_messages` or `exception`; a 5xx `exception` is a crash.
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

/// Talks to the Frappe backend; the only class that knows about HTTP / Dio.
class ApiClient {
  static const refreshMethod = 'essdee_attendance.api.refresh_access_token';
  static const logoutMethod = 'essdee_attendance.api.logout_mobile_app';

  final Dio dio;
  final TokenStore _tokenStore;
  AuthTokens? _tokens;

  /// This phone; null in the browser. Its headers go with every request.
  final AppDevice? device;

  void Function()? onSessionExpired;
  void Function()? onUpdateRequired;
  void Function(String message)? onDeviceInactive;

  ApiClient(this.dio, {TokenStore? tokenStore, this.device})
      : _tokenStore = tokenStore ?? MemoryTokenStore() {
    dio.options.headers.addAll(device?.headers ?? const {});
    dio.interceptors.add(_BearerTokenInterceptor(this));
  }

  /// [siteName] is sent as the Host header so one bench can serve many sites over an IP.
  static Future<ApiClient> create({
    required String baseUrl,
    String siteName = '',
    AppDevice? device,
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
    final api = ApiClient(dio, tokenStore: const SecureTokenStore(), device: device);
    await api.loadTokens();
    return api;
  }

  bool get hasTokens => _tokens != null;

  Future<void> loadTokens() async => _tokens = await _tokenStore.read();

  Future<void> saveTokens(AuthTokens? tokens) async {
    _tokens = tokens;
    await _tokenStore.write(tokens);
  }

  /// Sent without the access token so an expired one cannot trigger a refresh mid-revoke.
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

  /// Logs this phone out once, even when several calls fail together.
  Future<void> _endSession(ApiException reason) async {
    if (_tokens == null) return;
    await saveTokens(null);
    if (reason.kind == ApiErrorKind.deviceInactive) {
      onDeviceInactive?.call(reason.message);
    } else {
      onSessionExpired?.call();
    }
  }

  /// Only a 401/403 ends the session; a network error keeps the tokens.
  /// A 426 means this version is too old, so the update screen opens.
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
      if (status == 426) onUpdateRequired?.call();
      if (status == 401 || status == 403) await _endSession(ApiException.fromDio(e));
      return false;
    } on Object catch (e) {
      // A reply that is not the expected JSON: keep the tokens, fail this call.
      debugPrint('Unexpected token refresh reply: $e');
      return false;
    }
  }

  /// Development login with "api_key:api_secret"; null switches back to OAuth.
  void setApiToken(String? token) {
    if (token == null) {
      dio.options.headers.remove('Authorization');
    } else {
      dio.options.headers['Authorization'] = 'token $token';
    }
  }

  Future<dynamic> get(String method, [Map<String, dynamic>? params]) => _send(
    () => dio.get('/api/method/$method', queryParameters: _encode(params)),
    isRead: true,
  );

  /// Sends no token, for guest methods that must work with an expired one.
  /// [retry] false: one try, for checks that go on without an answer.
  Future<dynamic> getAsGuest(String method, Map<String, dynamic> params, {bool retry = true}) => _send(
    () => dio.get(
      '/api/method/$method',
      queryParameters: _encode(params),
      options: Options(extra: {_skipAuth: true}),
    ),
    isRead: retry,
  );

  /// JSON body, so list and map arguments reach Python as lists and dicts.
  Future<dynamic> post(String method, [Map<String, dynamic>? params]) => _send(
    () => dio.post(
      '/api/method/$method',
      data: params,
      options: Options(contentType: Headers.jsonContentType),
    ),
  );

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

  Future<void> delete(String doctype, String name) async {
    await _send(() => dio.delete('/api/resource/$doctype/$name'), raw: true);
  }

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
      // A stalled upload fails instead of hanging the Save forever.
      () => dio.post('/api/method/upload_file', data: form, options: Options(sendTimeout: uploadTimeout)),
    ) as Map<String, dynamic>;
    return saved['file_url'] as String;
  }

  /// The whole upload's limit (Dio times the full send): a 10 MB file needs about 57 KB/s.
  static const uploadTimeout = Duration(minutes: 3);

  /// Files bigger than this are stopped mid-download instead of filling the phone's memory.
  static const maxDownloadBytes = 25 * 1024 * 1024;

  Future<Uint8List> download(String url) async {
    var isTooLarge = false;
    try {
      final response = await _send(
        () {
          final cancel = CancelToken();
          return dio.get<List<int>>(
            url,
            cancelToken: cancel,
            options: Options(responseType: ResponseType.bytes),
            onReceiveProgress: (received, total) {
              if (received > maxDownloadBytes || total > maxDownloadBytes) {
                isTooLarge = true;
                cancel.cancel();
              }
            },
          );
        },
        raw: true,
        isRead: true,
      );
      return response is Uint8List ? response : Uint8List.fromList(response as List<int>); // no second copy
    } on ApiException {
      if (isTooLarge) throw const ApiException("This file is larger than 25 MB, too big to open in the app.");
      rethrow;
    }
  }

  /// Frappe expects lists and maps as JSON text.
  static Map<String, dynamic>? _encode(Map<String, dynamic>? params) =>
      params?.map(
        (key, value) => MapEntry(
          key,
          value is List || value is Map ? jsonEncode(value) : value,
        ),
      );

  /// True while the server cannot be reached; drives the "No connection" banner.
  final ValueNotifier<bool> isOffline = ValueNotifier(false);

  List<Duration> retryDelays = const [Duration(seconds: 1), Duration(seconds: 2)];

  /// Retries reads on temporary failures; never writes, since a timed-out save may have reached the server.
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
        if (error.kind == ApiErrorKind.updateRequired) onUpdateRequired?.call();
        if (error.kind == ApiErrorKind.deviceInactive) await _endSession(error);
        if (!isRead || !error.isWorthRetrying || attempt >= retryDelays.length) {
          isOffline.value = error.kind == ApiErrorKind.noInternet;
          throw error;
        }
        await Future.delayed(retryDelays[attempt]);
      }
    }
  }
}

const _skipAuth = 'skipAuth';

/// Adds the Bearer token; on a 401 the first queued call refreshes and the rest retry.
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
    // HR's reason for logging this phone out must reach the login screen as is.
    if (ApiException.fromDio(err).kind == ApiErrorKind.deviceInactive) return handler.next(err);
    // Plain Dio: a queued interceptor waiting on its own Dio would deadlock.
    final plainDio = Dio(api.dio.options)..httpClientAdapter = api.dio.httpClientAdapter;
    final alreadyRefreshed = request.headers['Authorization'] != _bearer(tokens);
    if (!alreadyRefreshed && !await api._refreshTokens(plainDio)) {
      return handler.next(err);
    }
    // The session may have ended while this call waited in the queue.
    final fresh = api._tokens;
    if (fresh == null) return handler.next(err);
    request.headers['Authorization'] = _bearer(fresh);
    final body = request.data;
    if (body is FormData) request.data = body.clone(); // a sent FormData cannot be re-sent
    try {
      handler.resolve(await plainDio.fetch(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}
