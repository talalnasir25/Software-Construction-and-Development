import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// A problem the user should read, for example "This time has already passed."
class ApiException implements Exception {
  const ApiException(this.message, {this.code = '', this.details = const {}});

  final String message;

  /// Short name of the problem, for example "PAST_TIME". Empty if there is none.
  final String code;

  /// Everything else the backend sent with the error.
  final Map<String, dynamic> details;

  @override
  String toString() => message;
}

/// Sends requests to the backend on the PC and reads its JSON answers.
class ApiClient {
  ApiClient({this.baseUrl = '', http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// The address of the backend, for example "http://192.168.1.10:3000".
  String baseUrl;

  /// The login token. It goes along with every request after the login.
  String? token;

  /// Called when the backend no longer accepts the login token.
  void Function()? onLoginExpired;

  /// Called after every request: did Carp's backend answer?
  void Function(bool isOnline)? onConnection;

  /// Talks to another address, without the login.
  ApiClient at(String address) => ApiClient(baseUrl: address, client: _client);

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);

  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body, Duration? timeout}) =>
      _send('POST', path, body: body, timeout: timeout);

  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body}) => _send('PUT', path, body: body);

  Future<Map<String, dynamic>> patch(String path, {Map<String, dynamic>? body}) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    final (server, login) = (baseUrl, token);
    // A late answer from the address before says nothing about the one that is used now.
    void tell({required bool isOnline}) {
      if (server == baseUrl) onConnection?.call(isOnline);
    }

    final request = http.Request(method, Uri.parse('$baseUrl$path').replace(queryParameters: query));
    request.headers['Accept'] = 'application/json';
    if (login != null) request.headers['Authorization'] = 'Bearer $login';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout ?? const Duration(seconds: 15));
    } on TimeoutException {
      tell(isOnline: false);
      throw const ApiException('The server is taking too long. Please try again.', code: 'TIMEOUT');
    } on Exception {
      tell(isOnline: false);
      throw const ApiException("Can't reach the server. Is the PC on, and are you online?", code: 'OFFLINE');
    }

    final json = _decode(response);
    final error = json?['error'];
    final isOurs = response.statusCode < 400 ? json != null : error is Map<String, dynamic>;
    tell(isOnline: isOurs);
    if (response.statusCode < 400 && json != null) return json;

    if (error is! Map<String, dynamic>) {
      // Not from our backend: usually the internet tunnel saying that the PC is gone.
      throw const ApiException("The server didn't answer correctly. Is start.cmd running on the PC?", code: 'OFFLINE');
    }
    // The same for the login: another user may be logged in by now.
    if (response.statusCode == 401 && login != null && login == token) onLoginExpired?.call();
    throw ApiException(error['message'] as String, code: error['code'] as String, details: error);
  }

  Map<String, dynamic>? _decode(http.Response response) {
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      return json is Map<String, dynamic> ? json : null;
    } on FormatException {
      return null;
    }
  }
}
