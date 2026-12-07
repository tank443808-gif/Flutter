import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'tts_service.dart';

/// Typecast AI 성우 음성으로 읽는 TTS.
/// https://typecast.ai/docs — `POST /v1/text-to-speech` 로 mp3 를 받아 재생한다.
///
/// 실패하면(키 오류, 크레딧 부족, 네트워크 등) [fallback](기기 음성)으로 대신 읽어
/// 연습이 끊기지 않게 한다.
///
/// 주의: 웹 빌드에서는 API 키가 브라우저에 노출된다. 개발/시연용으로만 쓰고,
/// 배포 시에는 서버(프록시)를 거쳐 호출해야 한다 (Typecast 문서 권고).
class TypecastTtsService implements TtsService {
  TypecastTtsService({required this.apiKey, required this.fallback, http.Client? httpClient, AudioPlayer? player})
    : _http = httpClient ?? http.Client(),
      _playerOverride = player;

  final String apiKey;
  final http.Client _http;
  final TtsService fallback;
  final AudioPlayer? _playerOverride;
  AudioPlayer? _playerInstance;
  AudioPlayer get _player => _playerOverride ?? (_playerInstance ??= AudioPlayer());

  static const _base = 'https://api.typecast.ai';
  static const model = 'ssfm-v31';

  /// Typecast attribution (문서 안내: 직접 HTTP 호출 시 User-Agent 에 표기).
  /// 브라우저는 User-Agent 를 바꿀 수 없으므로 웹이 아닐 때만 보낸다.
  static const userAgent =
      'typecast-direct/1 dart-http typecast-integration/1 (source=api-page; generated_by=claude-code)';

  List<TtsVoice>? _voices;
  bool _disabled = false; // 인증/크레딧 오류 후에는 기기 음성만 사용
  String? _lastError;
  int _session = 0;
  Completer<void>? _playing;
  final _cache = <String, Uint8List>{}; // 같은 질문 다시 듣기 시 크레딧 절약

  @override
  String get providerLabel => _disabled ? '기기 음성 (Typecast 사용 불가)' : 'Typecast AI 성우';

  @override
  String? get lastError => _lastError;

  Map<String, String> get _headers => {
    'X-API-KEY': apiKey,
    'Content-Type': 'application/json',
    if (!kIsWeb) 'User-Agent': userAgent,
  };

  // ───────────────────────── 음성 목록 ─────────────────────────

  @override
  Future<List<TtsVoice>> koreanVoices() async {
    if (_disabled) return fallback.koreanVoices();
    if (_voices != null) return _voices!;
    try {
      final res = await _http
          .get(Uri.parse('$_base/v3/voices?model=$model'), headers: _headers)
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        _handleHttpError(res.statusCode);
        return await fallback.koreanVoices();
      }
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
      _voices = [for (final raw in list.whereType<Map>()) ?_toVoice(raw)];
      _lastError = null;
      return _voices!;
    } catch (_) {
      _lastError = 'Typecast 음성 목록을 불러오지 못했어요. 인터넷 연결을 확인해 주세요.';
      return fallback.koreanVoices();
    }
  }

  /// 면접관에 어울리는 한국인 앵커·기자·아나운서 성우 (추천 순).
  /// Typecast 목록에는 외국 성우도 섞여 있고 모국어 정보가 없어,
  /// 2026-12-01 에 음성 목록과 실제 합성으로 확인한 목소리를 우선 사용한다.
  static const interviewerVoiceIds = [
    'tc_6539f9a955c3de938ae20ed9', // 송진섭 앵커 (남, 중년)
    'tc_5feb213228b7247f8c8eb6d9', // 김경화 앵커 (여, 중년)
    'tc_66f4ecd1e386a91199bb0bf1', // 한태성 캐스터 (남, 중년)
    'tc_65e02cf60c83f6b4209f4343', // 최미란 (여, 청년)
    'tc_628d9dac4b8771d984874644', // 대길 (남, 중년)
    'tc_6731b2b2478a48710ecc9158', // 진희 (여, 청년)
    'tc_67919fb54fd00e0217d2cff0', // 승재 (남, 청년)
    'tc_69f2e455ea79fd197aa0476f', // 서현 (여, 청년)
    'tc_68d4b115f0486108a7eefb37', // 강일 (남, 청년)
    'tc_5e4f7a5da82e1f000aca31af', // 강수정 기자 (여, 청년)
    'tc_62031f928ddecaa631838f3f', // 김진행 (남, 청년)
  ];

  static TtsVoice? _toVoice(Map raw) {
    final id = raw['voice_id'] as String?;
    if (id == null || id.isEmpty) return null;
    final rank = interviewerVoiceIds.indexOf(id);
    final names = raw['voice_name'];
    final name = names is Map ? (names['kor'] ?? names['eng'] ?? id) as String : '$names';
    return TtsVoice(
      id: id,
      name: name,
      locale: 'ko-KR', // ssfm-v31 은 한국어(kor)를 지원
      provider: 'typecast',
      age: raw['age'] as String?,
      previewUrl: raw['preview_url'] as String?,
      interviewerRank: rank < 0 ? null : rank,
      knownGender: switch (raw['gender']) {
        'male' => VoiceGender.male,
        'female' => VoiceGender.female,
        _ => null,
      },
    );
  }

  // ───────────────────────── 읽기 ─────────────────────────

  @override
  Future<bool> speak(String text, {SpeakStyle style = const SpeakStyle()}) async {
    await stop();
    if (text.trim().isEmpty) return false;
    if (_disabled) return fallback.speak(text, style: style);

    final session = ++_session;
    final voice = pickVoice(await koreanVoices(), style.gender, preferId: style.voiceId);
    if (session != _session) return true; // 그 사이 중단됨
    if (voice?.id == null || voice!.provider != 'typecast') {
      return fallback.speak(text, style: style);
    }

    final Uint8List audio;
    try {
      audio = await _synthesize(text, voice.id!, style);
    } on _TypecastError catch (e) {
      _lastError = e.message;
      if (session != _session) return true;
      return fallback.speak(text, style: style); // 연습이 끊기지 않게 기기 음성으로
    }
    if (session != _session) return true;

    return _play(audio, session);
  }

  Future<Uint8List> _synthesize(String text, String voiceId, SpeakStyle style) async {
    final tempo = style.rate.clamp(0.5, 2.0);
    final key = '$voiceId|$tempo|$text';
    final cached = _cache[key];
    if (cached != null) return cached;

    final http.Response res;
    try {
      res = await _http
          .post(
            Uri.parse('$_base/v1/text-to-speech'),
            headers: _headers,
            body: jsonEncode({
              'voice_id': voiceId,
              'text': text.length > 2000 ? text.substring(0, 2000) : text,
              'model': model,
              'language': 'kor',
              'prompt': {'emotion_type': 'preset', 'emotion_preset': 'normal', 'emotion_intensity': 1.0},
              'output': {'volume': 100, 'audio_pitch': 0, 'audio_tempo': tempo, 'audio_format': 'mp3'},
            }),
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw const _TypecastError('Typecast 서버에 연결하지 못해 기기 음성으로 읽었어요.');
    }
    if (res.statusCode != 200) {
      throw _TypecastError(_handleHttpError(res.statusCode));
    }
    _lastError = null;
    if (_cache.length > 30) _cache.remove(_cache.keys.first);
    return _cache[key] = res.bodyBytes;
  }

  /// HTTP 오류를 안내 문구로 바꾸고, 계속 실패할 오류면 Typecast 사용을 멈춘다.
  String _handleHttpError(int status) {
    final msg = switch (status) {
      401 => 'Typecast API 키가 올바르지 않아요. env.json 의 TYPECAST_API_KEY 를 확인해 주세요.',
      402 => 'Typecast 크레딧이 부족해요. 기기 음성으로 대신 읽어요.',
      403 => 'Typecast API 키에 권한이 없어요(API 요금제 키인지 확인해 주세요). 기기 음성으로 대신 읽어요.',
      404 => 'Typecast 음성 또는 모델을 찾지 못했어요.',
      429 => 'Typecast 요청이 많아 잠시 제한되었어요. 기기 음성으로 대신 읽어요.',
      _ => 'Typecast 음성 생성에 실패했어요. ($status) 기기 음성으로 대신 읽어요.',
    };
    if (status == 401 || status == 402 || status == 403) _disabled = true;
    _lastError = msg;
    return msg;
  }

  Future<bool> _play(Uint8List audio, int session) async {
    final done = Completer<void>();
    _playing = done;
    final sub = _player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      await _player.play(BytesSource(audio, mimeType: 'audio/mpeg'));
      // 재생 완료 이벤트가 오지 않는 경우를 대비한 안전장치 (mp3 320kbps ≈ 40KB/초)
      final seconds = audio.length / 40000;
      await done.future.timeout(Duration(milliseconds: (seconds * 1000).round() + 5000), onTimeout: () {});
      return true;
    } catch (_) {
      _lastError = '음성을 재생하지 못했어요.';
      return false;
    } finally {
      await sub.cancel();
      if (identical(_playing, done)) _playing = null;
    }
  }

  @override
  Future<void> stop() async {
    _session++;
    final p = _playing;
    if (p != null) {
      try {
        await _player.stop();
      } catch (_) {}
      if (!p.isCompleted) p.complete();
    }
    await fallback.stop();
  }
}

class _TypecastError implements Exception {
  const _TypecastError(this.message);
  final String message;
}
