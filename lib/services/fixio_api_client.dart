import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../constants/app_config.dart';

typedef FirebaseIdTokenProvider = Future<String?> Function();

class FixioApiException implements Exception {
  const FixioApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'FixioApiException($code): $message';
}

class FixioApiClient {
  static final Uri defaultBaseUri = AppConfig.fixioApiBaseUri;

  final FirebaseAuth? _configuredAuth;
  final FirebaseIdTokenProvider? _configuredIdTokenProvider;
  final http.Client _httpClient;
  final Uri _baseUri;
  final Duration timeout;

  FixioApiClient({
    FirebaseAuth? auth,
    FirebaseIdTokenProvider? idTokenProvider,
    http.Client? httpClient,
    Uri? baseUri,
    this.timeout = const Duration(seconds: 75),
  }) : _configuredAuth = auth,
       _configuredIdTokenProvider = idTokenProvider,
       _httpClient = httpClient ?? http.Client(),
       _baseUri = baseUri ?? defaultBaseUri;

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final token = await _loadIdToken();
    if (token == null || token.trim().isEmpty) {
      throw const FixioApiException(
        code: 'unauthenticated',
        statusCode: 401,
        message: 'A signed-in Firebase user is required.',
      );
    }

    final Uri uri = _baseUri.resolve(
      path.startsWith('/') ? path.substring(1) : path,
    );
    late final http.Response response;
    try {
      response = await _httpClient
          .post(
            uri,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${token.trim()}',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const FixioApiException(
        code: 'timeout',
        message: 'The Fixio service took too long to respond. Try again.',
      );
    } on http.ClientException {
      throw const FixioApiException(
        code: 'network_error',
        message: 'Could not connect to Fixio. Check your connection and retry.',
      );
    }

    final decoded = _decodeBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded is Map ? decoded['error'] : null;
      final errorCode = error is Map && error['code'] is String
          ? error['code'] as String
          : 'http_error';
      final serverMessage = error is Map && error['message'] is String
          ? error['message'] as String
          : null;
      throw FixioApiException(
        code: errorCode,
        statusCode: response.statusCode,
        message: _safeErrorMessage(response.statusCode, serverMessage),
      );
    }

    if (decoded is! Map) {
      throw const FixioApiException(
        code: 'invalid_response',
        message: 'The Fixio service returned an invalid response.',
      );
    }
    try {
      return Map<String, dynamic>.from(decoded);
    } on TypeError {
      throw const FixioApiException(
        code: 'invalid_response',
        message: 'The Fixio service returned an invalid response.',
      );
    }
  }

  Future<String?> _loadIdToken() async {
    try {
      final token = _configuredIdTokenProvider != null
          ? await _configuredIdTokenProvider().timeout(timeout)
          : await (_configuredAuth ?? FirebaseAuth.instance).currentUser
                ?.getIdToken()
                .timeout(timeout);
      return token;
    } on TimeoutException {
      throw const FixioApiException(
        code: 'timeout',
        message: 'Firebase authentication took too long. Try again.',
      );
    } on FirebaseAuthException {
      throw const FixioApiException(
        code: 'unauthenticated',
        statusCode: 401,
        message: 'Your Firebase session is unavailable. Sign in again.',
      );
    }
  }

  dynamic _decodeBody(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  String _safeErrorMessage(int statusCode, String? serverMessage) {
    if (statusCode == 400) {
      return serverMessage ?? 'The request could not be validated.';
    }
    if (statusCode == 401) {
      return 'Your session is no longer valid. Sign in again.';
    }
    if (statusCode == 403) {
      return 'You are not authorized to perform this action.';
    }
    if (statusCode >= 500) {
      return 'The Fixio service is temporarily unavailable. Try again.';
    }
    return serverMessage ?? 'The request could not be completed.';
  }

  void close() => _httpClient.close();
}
