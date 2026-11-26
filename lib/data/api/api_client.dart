import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Error from the Frappe server, with a message we can show to the user.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Talks to the Frappe backend. The ONLY class that knows about HTTP / Dio.
///
/// Frappe has 2 kinds of URLs:
///  - `/api/method/<dotted.python.path>` -> runs a @frappe.whitelist() function
///  - `/api/resource/<DocType>[/<name>]` -> generic list / read / create / update
///
/// Login is cookie based: login_user() makes Frappe send a `sid` cookie, and
/// every later request must send it back. [CookieManager] does that for us.
class ApiClient {
  final Dio dio;

  ApiClient(this.dio);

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
    // On web the browser keeps the cookie itself (needs CORS + credentials).
    if (!kIsWeb) {
      final dir = await getApplicationSupportDirectory();
      // Persist = cookie saved in a file, so the login survives app restarts.
      final jar = PersistCookieJar(
        storage: FileStorage('${dir.path}/cookies/'),
      );
      dio.interceptors.add(CookieManager(jar));
    }
    return ApiClient(dio);
  }

  /// Development login: "api_key:api_secret" of a User. Every call is then
  /// made as that User without a session. null -> back to cookie login.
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
  Future<List<Map<String, dynamic>>> getList(
    String doctype, {
    required List<String> fields,
    List<List<Object?>> filters = const [],
    String? orderBy,
    int limit = 100,
  }) async {
    final data = await _send(
      () => dio.get(
        '/api/resource/$doctype',
        queryParameters: {
          'fields': jsonEncode(fields),
          'filters': jsonEncode(filters),
          'order_by': ?orderBy,
          'limit_page_length': limit,
        },
      ),
      key: 'data',
    );
    return (data as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getDoc(String doctype, String name) async =>
      await _send(() => dio.get('/api/resource/$doctype/$name'), key: 'data')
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

  /// Runs the request, returns body[key] (Frappe wraps results in
  /// "message" for methods and "data" for resources), and turns every
  /// failure into an [ApiException].
  Future<dynamic> _send(
    Future<Response<dynamic>> Function() request, {
    String key = 'message',
    bool raw = false,
  }) async {
    try {
      final response = await request();
      if (raw) return response.data;
      final body = response.data;
      return body is Map<String, dynamic> ? body[key] : body;
    } on DioException catch (e) {
      throw ApiException(_errorMessage(e), statusCode: e.response?.statusCode);
    }
  }

  /// Frappe puts the readable error in `_server_messages` (a JSON list of
  /// JSON strings) or in `exception` ("frappe.exceptions.X: message").
  static String _errorMessage(DioException e) {
    final body = e.response?.data;
    if (body is Map<String, dynamic>) {
      final serverMessages = body['_server_messages'];
      if (serverMessages is String) {
        try {
          final first = jsonDecode(
            (jsonDecode(serverMessages) as List).first as String,
          );
          return _stripHtml(first['message'].toString());
        } catch (_) {
          /* fall through to the next format */
        }
      }
      final exception = body['exception'];
      if (exception is String) return _stripHtml(exception.split(': ').last);
    }
    if (e.response?.statusCode == 403) {
      return 'Session expired. Please log in again.';
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Cannot reach the server. Check your internet / server URL.';
    }
    return e.message ?? 'Something went wrong';
  }

  static String _stripHtml(String text) =>
      text.replaceAll(RegExp(r'<[^>]*>'), '');
}
