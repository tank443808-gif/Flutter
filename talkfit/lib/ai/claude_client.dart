import 'dart:convert';

import 'package:http/http.dart' as http;

import 'llm_client.dart';

/// AI 호출 실패 시 사용자에게 보여줄 메시지를 담는 예외
class AiException implements Exception {
  const AiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Claude Messages API 를 HTTP 로 호출하는 최소 클라이언트.
/// (Dart 용 공식 SDK 가 없어 REST 를 직접 사용)
///
/// 주의: 웹 빌드에서 API 키를 앱에 넣으면 브라우저에서 키가 노출된다.
/// 개발/시연용으로만 사용하고, 배포 시에는 서버(프록시)를 거쳐 호출해야 한다.
class ClaudeClient implements JsonLlmClient {
  ClaudeClient(this._apiKey, {http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final String _apiKey;
  final http.Client _http;

  static const model = 'claude-opus-5-5';

  @override
  String get label => 'Claude ($model)';
  static final _endpoint = Uri.parse('https://api.anthropic.com/v1/messages');

  /// 구조화된 출력(JSON 스키마)으로 응답을 받아 Map 으로 돌려준다.
  @override
  Future<Map<String, dynamic>> createJson({
    required String system,
    required String user,
    required Map<String, dynamic> schema,
    String effort = 'low',
    int maxTokens = 16000,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    final http.Response res;
    try {
      res = await _http
          .post(
            _endpoint,
            headers: {
              'content-type': 'application/json',
              'x-api-key': _apiKey,
              'anthropic-version': '2026-10-21',
              // 안전 분류기가 요청을 거절하면 서버에서 다른 모델로 자동 재시도
              'anthropic-beta': 'server-side-fallback-2026-07-01',
              // 웹(브라우저)에서 직접 호출할 때 필요한 CORS 허용 헤더
              'anthropic-dangerous-direct-browser-access': 'true',
            },
            body: jsonEncode({
              'model': model,
              'max_tokens': maxTokens,
              'fallbacks': 'default',
              'system': system,
              'output_config': {
                'effort': effort,
                'format': {'type': 'json_schema', 'schema': schema},
              },
              'messages': [
                {'role': 'user', 'content': user},
              ],
            }),
          )
          .timeout(timeout);
    } on AiException {
      rethrow;
    } catch (_) {
      throw const AiException('네트워크에 연결할 수 없어요. 인터넷 연결을 확인하고 다시 시도해 주세요.');
    }

    final Map<String, dynamic> body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw AiException('AI 서버 응답을 읽지 못했어요. (HTTP ${res.statusCode})');
    }

    if (res.statusCode != 200) {
      throw AiException(_httpErrorMessage(res.statusCode, body));
    }

    switch (body['stop_reason']) {
      case 'refusal':
        throw const AiException('AI가 이 요청에 응답하지 못했어요. 답변 내용을 바꿔 다시 시도해 주세요.');
      case 'max_tokens':
        throw const AiException('AI 응답이 너무 길어 중간에 끊겼어요. 다시 시도해 주세요.');
    }

    final text = (body['content'] as List)
        .whereType<Map<String, dynamic>>()
        .where((b) => b['type'] == 'text')
        .map((b) => b['text'] as String)
        .join();
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const AiException('AI 응답 형식이 올바르지 않아요. 다시 시도해 주세요.');
    }
  }

  static String _httpErrorMessage(int status, Map<String, dynamic> body) {
    final detail = (body['error'] as Map?)?['message'];
    return switch (status) {
      401 => 'API 키가 올바르지 않아요. 실행 시 넣은 ANTHROPIC_API_KEY 를 확인해 주세요.',
      403 => 'API 키에 이 요청 권한이 없어요.',
      429 => '요청이 많아 잠시 제한되었어요. 잠시 후 다시 시도해 주세요.',
      529 || >= 500 => 'AI 서버가 혼잡해요. 잠시 후 다시 시도해 주세요.',
      _ => 'AI 요청에 실패했어요. ($status${detail != null ? ': $detail' : ''})',
    };
  }
}
