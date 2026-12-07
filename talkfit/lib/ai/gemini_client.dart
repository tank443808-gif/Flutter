import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'claude_client.dart' show AiException;
import 'llm_client.dart';

/// Google Gemini (Interactions API) 를 HTTP 로 호출하는 클라이언트.
/// https://aistudio.google.com/docs — `POST /v1beta/interactions`
///
/// 주의: 웹 빌드에서는 API 키가 브라우저에 노출된다. 개발/시연용으로만 쓰고,
/// 배포 시에는 서버(프록시)를 거쳐 호출해야 한다.
class GeminiClient implements JsonLlmClient {
  GeminiClient(this._apiKey, {http.Client? httpClient, this.model = defaultModel, this.fastModel = defaultFastModel})
    : _http = httpClient ?? http.Client();

  final String _apiKey;
  final http.Client _http;

  /// 평가·성장 분석용 (정확도 우선)
  final String model;

  /// 면접 질문용 (속도 우선)
  final String fastModel;

  /// 정식(Stable) 버전, 무료 구간 있음 (2026-12 문서 기준).
  /// 실측(2026-12-07): gemini-3.6-flash 는 질문 1개에 30~70초, flash-lite 는 약 1초.
  static const defaultModel = 'gemini-3.6-flash';
  static const defaultFastModel = 'gemini-3.5-flash-lite';
  static final _endpoint = Uri.parse('https://generativelanguage.googleapis.com/v1beta/interactions');

  @override
  String get label => 'Gemini ($model)';

  /// effort 에 따라 모델과 생각 수준을 고른다.
  /// 실측(2026-12-08): gemini-3.6-flash 는 무료 사용량이 하루 20회뿐이고 응답도 느려(7~120초),
  /// 기본은 빠른 flash-lite 로 하고 3.6-flash 는 과부하·한도 시 대체용으로만 쓴다.
  /// low(대화 중 질문) → minimal / medium(답변 분석·성장 분석) → low / high → 3.6-flash
  (String, String) _route(String effort) => switch (effort) {
    'low' => (fastModel, 'minimal'),
    'high' => (model, 'medium'),
    _ => (fastModel, 'low'),
  };

  @override
  Future<Map<String, dynamic>> createJson({
    required String system,
    required String user,
    required Map<String, dynamic> schema,
    String effort = 'low',
    int maxTokens = 16000,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    final (primary, thinking) = _route(effort);
    final other = primary == fastModel ? model : fastModel;
    // 서버 일시 과부하(5xx)면 잠시 뒤 한 번 더, 그래도 안 되면 다른 Gemini 모델로 시도
    final attempts = [(primary, thinking), (primary, thinking), (other, other == fastModel ? 'minimal' : 'low')];
    _GeminiBusy? lastBusy;
    for (var i = 0; i < attempts.length; i++) {
      if (i == 1) {
        // 분당 한도면 Gemini 가 알려준 시간만큼(최대 [maxRateLimitWait]) 기다렸다가 같은 모델로 다시
        final wait = lastBusy?.retryAfter;
        await Future<void>.delayed(wait != null && wait <= maxRateLimitWait ? wait : retryDelay);
      }
      try {
        return await _send(
          model: attempts[i].$1,
          thinking: attempts[i].$2,
          system: system,
          user: user,
          schema: schema,
          maxTokens: maxTokens,
          timeout: timeout,
        );
      } on _GeminiBusy catch (e) {
        lastBusy = e;
        // 하루 한도처럼 오래 기다려야 하는 한도면 같은 모델 재시도는 건너뛰고 바로 다른 모델로
        final wait = e.retryAfter;
        if (e.rateLimited && i == 0 && (wait == null || wait > maxRateLimitWait)) i++;
      }
    }
    throw AiException(lastBusy?.message ?? 'Gemini 서버가 혼잡해요. 잠시 후 다시 시도해 주세요.');
  }

  /// 과부하 재시도 전 대기 시간 (테스트에서는 0)
  Duration retryDelay = const Duration(seconds: 2);

  /// 분당 한도에 걸렸을 때 기다려 볼 최대 시간
  Duration maxRateLimitWait = const Duration(seconds: 35);

  /// "Please retry in 29s" / "retry in 16h34m37s" 에서 대기 시간을 읽는다.
  static Duration? parseRetryAfter(String message) {
    final m = RegExp(r'retry in ((?:\d+h)?(?:\d+m)?(?:\d+(?:\.\d+)?s)?)').firstMatch(message);
    if (m == null || m.group(1)!.isEmpty) return null;
    int part(String unit) =>
        int.tryParse(RegExp('(\\d+)(?:\\.\\d+)?$unit').firstMatch(m.group(1)!)?.group(1) ?? '') ?? 0;
    final d = Duration(hours: part('h'), minutes: part('m'), seconds: part('s') + 1);
    return d;
  }

  Future<Map<String, dynamic>> _send({
    required String model,
    required String thinking,
    required String system,
    required String user,
    required Map<String, dynamic> schema,
    required int maxTokens,
    required Duration timeout,
  }) async {
    final useModel = model;
    final http.Response res;
    try {
      res = await _http
          .post(
            _endpoint,
            headers: {
              'content-type': 'application/json',
              'x-goog-api-key': _apiKey,
              // 브라우저에서는 이 헤더가 CORS 로 차단되어 웹에서는 보내지 않는다
              if (!kIsWeb) 'Api-Revision': '2026-05-20',
            },
            body: jsonEncode({
              'model': useModel,
              'system_instruction': system,
              'input': user,
              'store': false,
              'generation_config': {'thinking_level': thinking, 'max_output_tokens': maxTokens},
              'response_format': {'type': 'text', 'mime_type': 'application/json', 'schema': schema},
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      // 응답이 늦는 요청은 기다리지 않고 다시 시도하거나 다른 모델로 넘긴다
      throw const _GeminiBusy('AI 응답이 너무 오래 걸려요. 잠시 후 다시 시도해 주세요.');
    } catch (_) {
      throw const AiException('네트워크에 연결할 수 없어요. 인터넷 연결을 확인하고 다시 시도해 주세요.');
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw AiException('Gemini 응답을 읽지 못했어요. (HTTP ${res.statusCode})');
    }
    if (res.statusCode >= 500) throw _GeminiBusy(_httpErrorMessage(res.statusCode, body));
    // 무료 사용량 한도는 모델마다 따로 → 다른 모델로 넘길 수 있게 재시도 대상으로
    if (res.statusCode == 429) {
      final raw = '${(body['error'] is Map) ? (body['error'] as Map)['message'] : ''}';
      throw _GeminiBusy(_httpErrorMessage(429, body), rateLimited: true, retryAfter: parseRetryAfter(raw));
    }
    if (res.statusCode != 200) throw AiException(_httpErrorMessage(res.statusCode, body));

    if (body['status'] == 'incomplete') {
      throw const AiException('AI 응답이 너무 길어 중간에 끊겼어요. 다시 시도해 주세요.');
    }

    final text = extractText(body);
    if (text.trim().isEmpty) {
      throw const AiException('AI가 응답을 만들지 못했어요. 다시 시도해 주세요.');
    }
    try {
      return jsonDecode(_stripFence(text)) as Map<String, dynamic>;
    } catch (_) {
      throw const AiException('AI 응답 형식이 올바르지 않아요. 다시 시도해 주세요.');
    }
  }

  /// steps 중 model_output 의 text 블록만 모은다 (thought 단계는 제외).
  static String extractText(Map<String, dynamic> body) {
    final b = StringBuffer();
    for (final step in (body['steps'] as List? ?? const []).whereType<Map>()) {
      if (step['type'] != 'model_output') continue;
      for (final block in (step['content'] as List? ?? const []).whereType<Map>()) {
        if (block['type'] == 'text') b.write(block['text'] ?? '');
      }
    }
    return b.toString();
  }

  static String _stripFence(String s) {
    final t = s.trim();
    if (!t.startsWith('```')) return t;
    return t.replaceFirst(RegExp(r'^```(?:json)?\s*'), '').replaceFirst(RegExp(r'```\s*$'), '').trim();
  }

  static String _httpErrorMessage(int status, Map<String, dynamic> body) {
    final err = body['error'];
    final detail = err is Map ? err['message'] : null;
    return switch (status) {
      403 when '$detail'.contains('free tier is not available') =>
        '이 Google 프로젝트에서는 Gemini 무료 사용이 막혀 있어요. 개인 Google 계정으로 새 API 키를 만들거나, '
            'AI Studio 에서 결제(유료 요금제)를 설정해 주세요.',
      400 when '$detail'.contains('API key') => 'Gemini API 키가 올바르지 않아요. env.json 의 GEMINI_API_KEY 를 확인해 주세요.',
      401 || 403 => 'Gemini API 키가 올바르지 않거나 권한이 없어요. env.json 의 GEMINI_API_KEY 를 확인해 주세요.',
      404 => 'Gemini 모델($defaultModel)을 찾지 못했어요.',
      429 => 'Gemini 무료 사용량(요청 한도)을 넘었어요. 잠시 후 다시 시도해 주세요.',
      >= 500 => 'Gemini 서버가 혼잡해요. 잠시 후 다시 시도해 주세요.',
      _ => 'AI 요청에 실패했어요. ($status${detail != null ? ': $detail' : ''})',
    };
  }
}

/// 서버 일시 과부하(5xx) — 재시도 대상
class _GeminiBusy implements Exception {
  const _GeminiBusy(this.message, {this.rateLimited = false, this.retryAfter});
  final String message;

  /// 사용량 한도(429)로 거절됨
  final bool rateLimited;

  /// 다시 시도해도 되는 시점까지 남은 시간 (Gemini 안내)
  final Duration? retryAfter;
}
