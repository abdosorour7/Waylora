import 'package:dio/dio.dart';

/// Base URL of the `ai` Cloud Function, e.g.
/// `https://europe-west1-<project>.cloudfunctions.net/ai`.
///
/// Pass via `flutter run --dart-define-from-file=env.json` with
/// `"AI_CHAT_BASE_URL": "..."` in env.json (git-ignored).
const String aiChatBaseUrl = String.fromEnvironment('AI_CHAT_BASE_URL');

/// A failed call, with the server's error `code` (or a client-side one:
/// `network`, `timeout`, `not_configured`, `unauthenticated`, `bad_response`).
class AiChatApiException implements Exception {
  const AiChatApiException(this.code, {this.statusCode, this.retryAfter});

  final String code;
  final int? statusCode;
  final Duration? retryAfter;

  /// Whether sending the same message again can succeed.
  bool get isRetryable => const {
    'network',
    'timeout',
    'request_in_progress',
    'model_rate_limited',
    'model_unavailable',
    'model_invalid_output',
    'internal',
    'bad_response',
  }.contains(code);

  @override
  String toString() => 'AiChatApiException($code, $statusCode)';
}

/// Returns a Firebase ID token, or `null` when nobody is signed in.
typedef IdTokenProvider = Future<String?> Function({bool forceRefresh});

abstract class AiChatRemoteDataSource {
  /// Posts one message to `/v1/chat` and returns the decoded response.
  Future<Map<String, dynamic>> sendMessage(Map<String, dynamic> body);
}

class DioAiChatRemoteDataSource implements AiChatRemoteDataSource {
  DioAiChatRemoteDataSource({
    required this._idToken,
    this._baseUrl = aiChatBaseUrl,
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               // The server may call the model twice (one repair attempt).
               receiveTimeout: const Duration(seconds: 70),
               contentType: Headers.jsonContentType,
               responseType: ResponseType.json,
             ),
           );

  final IdTokenProvider _idToken;
  final String _baseUrl;
  final Dio _dio;

  @override
  Future<Map<String, dynamic>> sendMessage(Map<String, dynamic> body) async {
    if (_baseUrl.isEmpty) throw const AiChatApiException('not_configured');
    try {
      return await _post(body, forceRefresh: false);
    } on AiChatApiException catch (e) {
      // An expired token is refreshed once; the same requestId makes this safe.
      if (e.code != 'invalid_token') rethrow;
      return _post(body, forceRefresh: true);
    }
  }

  Future<Map<String, dynamic>> _post(
    Map<String, dynamic> body, {
    required bool forceRefresh,
  }) async {
    final token = await _idToken(forceRefresh: forceRefresh);
    if (token == null) throw const AiChatApiException('unauthenticated');
    try {
      final response = await _dio.post<Object?>(
        '$_baseUrl/v1/chat',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final data = response.data;
      if (data is Map<String, dynamic>) return data;
      throw const AiChatApiException('bad_response');
    } on DioException catch (e) {
      throw _translate(e);
    }
  }

  static AiChatApiException _translate(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const AiChatApiException('timeout');
      case DioExceptionType.connectionError:
        return const AiChatApiException('network');
      default:
        break;
    }
    final response = e.response;
    if (response == null) return const AiChatApiException('network');

    final data = response.data;
    final error = data is Map ? data['error'] : null;
    final code = error is Map && error['code'] is String
        ? error['code'] as String
        : 'internal';
    final seconds = error is Map && error['retryAfterSeconds'] is num
        ? (error['retryAfterSeconds'] as num).toInt()
        : int.tryParse(response.headers.value('retry-after') ?? '');
    return AiChatApiException(
      code,
      statusCode: response.statusCode,
      retryAfter: seconds == null ? null : Duration(seconds: seconds),
    );
  }
}
