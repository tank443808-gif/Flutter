import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../models.dart' show VoiceGender;
import 'typecast_tts_service.dart';

export '../models.dart' show VoiceGender;

/// 사용할 수 있는 음성 하나 (기기 음성 또는 Typecast AI 성우)
class TtsVoice {
  const TtsVoice({
    required this.name,
    required this.locale,
    this.id,
    this.knownGender,
    this.age,
    this.provider = 'device',
    this.previewUrl,
    this.interviewerRank,
  });

  /// 면접관 추천 순위 (0 이 가장 추천, null 이면 추천 목록에 없음)
  final int? interviewerRank;
  bool get recommended => interviewerRank != null;
  final String name;
  final String locale;

  /// Typecast voice_id 등 외부 서비스의 음성 ID
  final String? id;

  /// 서비스가 알려 준 성별 (없으면 이름으로 추정)
  final VoiceGender? knownGender;

  /// Typecast 연령대: child | teenager | young_adult | middle_age | elder
  final String? age;
  final String provider;
  final String? previewUrl;

  bool get isKorean => locale.toLowerCase().replaceAll('_', '-').startsWith('ko');

  /// 성별 (모르면 null)
  VoiceGender? get gender => knownGender ?? classifyGender(name);

  /// 신경망(Neural/Natural) 음성처럼 사람 목소리에 가까운지
  bool get isNatural {
    if (provider == 'typecast') return true;
    final n = name.toLowerCase();
    return n.contains('natural') ||
        n.contains('neural') ||
        n.contains('online') ||
        n.contains('wavenet') ||
        n.contains('network');
  }

  /// 화면에 보여줄 이름
  String get displayName => name.replaceAll(RegExp(r'\s*-\s*Korean \([^)]*\)'), '').trim();

  /// 알려진 한국어 음성 이름으로 성별 추정
  static VoiceGender? classifyGender(String name) {
    final n = name.toLowerCase();
    const male = ['injoon', 'hyunsu', 'bongjin', 'gookmin', 'male', 'koc-', 'kod-', '남성'];
    const female = [
      'sunhi', 'heami', 'jimin', 'seohyeon', 'soonbok', 'yujin', 'female', 'google 한국', 'ism-', 'kob-', 'yuna',
      'sora', '여성', //
    ];
    if (male.any(n.contains)) return VoiceGender.male;
    if (female.any(n.contains)) return VoiceGender.female;
    return null;
  }
}

/// 읽는 방식 (역할·상황에 맞춘 말투)
class SpeakStyle {
  const SpeakStyle({
    this.gender = VoiceGender.auto,
    this.rate = 1.0,
    this.pitch = 1.0,
    this.sentencePause,
    this.voiceId,
  });

  /// 실제 면접관처럼: 조금 차분한 속도, 문장 사이 짧은 쉼
  factory SpeakStyle.interviewer(VoiceGender gender, {String? voiceId}) => SpeakStyle(
    gender: gender,
    rate: 0.92,
    pitch: gender == VoiceGender.male ? 0.95 : 1.0,
    sentencePause: const Duration(milliseconds: 380),
    voiceId: voiceId,
  );

  /// 대화 상대·청중: 보통 속도
  factory SpeakStyle.casual(VoiceGender gender, {String? voiceId}) =>
      SpeakStyle(gender: gender, rate: 1.0, sentencePause: const Duration(milliseconds: 250), voiceId: voiceId);

  final VoiceGender gender;

  /// 사용자가 직접 고른 목소리 ID (Typecast voice_id). 없으면 자동 선택
  final String? voiceId;

  /// 1.0 = 플랫폼의 보통 속도
  final double rate;
  final double pitch;

  /// 문장 사이 쉬는 시간 (null 이면 한 번에 읽음)
  final Duration? sentencePause;
}

/// 가장 실제 사람 같은 한국어 음성을 고른다.
/// 우선순위: 직접 고른 목소리 → 원하는 성별 → 면접관 추천 성우 → 신경망(Natural) 음성 → Google 음성 → 기타
TtsVoice? pickVoice(List<TtsVoice> voices, VoiceGender want, {String? preferId}) {
  final ko = voices.where((v) => v.isKorean).toList();
  if (ko.isEmpty) return null;
  if (preferId != null) {
    for (final v in ko) {
      if (v.id == preferId) return v;
    }
  }
  int score(TtsVoice v) {
    var s = 0;
    if (want != VoiceGender.auto && v.gender == want) s += 1000;
    if (v.interviewerRank case final r?) s += 500 - r * 10;
    if (v.isNatural) s += 100;
    if (v.name.toLowerCase().contains('google')) s += 50;
    if (v.locale.toLowerCase().replaceAll('_', '-') == 'ko-kr') s += 5;
    // 면접관다운 연령대 우선, 어린 목소리는 제외에 가깝게
    s += switch (v.age) {
      'middle_age' => 30,
      'young_adult' => 20,
      'elder' => 5,
      'child' || 'teenager' => -500,
      _ => 0,
    };
    return s;
  }

  ko.sort((a, b) => score(b).compareTo(score(a)));
  return ko.first;
}

/// 문장 단위로 나눈다 (마침표·물음표·느낌표 뒤)
List<String> splitSentences(String text) =>
    text.split(RegExp(r'(?<=[.?!。？！])\s+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

/// AI 음성 출력(TTS) 추상화. 테스트에서는 가짜 구현으로 바꿔 끼운다.
abstract class TtsService {
  /// 앱 전체에서 쓰는 인스턴스 (테스트에서 교체 가능)
  /// `TYPECAST_API_KEY` 가 있으면 Typecast AI 성우, 없으면 기기 음성
  static TtsService instance = create();

  static TtsService create() {
    const key = String.fromEnvironment('TYPECAST_API_KEY');
    final device = DeviceTtsService();
    return key.isEmpty ? device : TypecastTtsService(apiKey: key, fallback: device);
  }

  /// 사람이 읽을 수 있는 서비스 이름
  String get providerLabel => '기기 음성';

  /// 마지막 음성 출력 오류 (설정 화면 안내용)
  String? get lastError => null;

  /// 이 기기에서 쓸 수 있는 한국어 음성 목록
  Future<List<TtsVoice>> koreanVoices();

  /// [style] 에 맞는 목소리로 [text] 를 읽는다. 다 읽거나, [stop] 되거나, 실패하면 완료된다.
  /// 음성 출력을 쓸 수 없으면 false 를 돌려준다(텍스트만으로 계속 진행).
  Future<bool> speak(String text, {SpeakStyle style = const SpeakStyle()});

  /// 읽기 중단
  Future<void> stop();
}

/// 기기/브라우저의 음성 합성을 사용하는 구현 (flutter_tts 패키지)
/// - 웹: 브라우저 speechSynthesis (Edge 의 Natural 음성이 가장 자연스럽다)
/// - Android/iOS/macOS/Windows: 각 OS 음성 합성
class DeviceTtsService implements TtsService {
  @override
  String get providerLabel => '기기 음성';

  @override
  String? get lastError => null;

  final FlutterTts _tts = FlutterTts();
  bool _configured = false;
  bool _available = true;
  List<TtsVoice>? _voices;
  String? _currentVoice;

  Completer<bool>? _utterance;
  int _session = 0;

  static final bool _mobile =
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// 플랫폼마다 "보통 속도" 기준값이 다르다 (Android/iOS 0.5, 웹/Windows/macOS 1.0)
  static double get _baseRate => _mobile ? 0.5 : 1.0;

  Future<void> _configure() async {
    if (_configured) return;
    _configured = true;
    try {
      _tts
        ..setCompletionHandler(() => _finishUtterance(true))
        ..setCancelHandler(() => _finishUtterance(true))
        ..setErrorHandler((_) => _finishUtterance(false));
      await _tts.setLanguage('ko-KR');
      await _tts.setVolume(1.0);
    } catch (_) {
      _available = false;
    }
  }

  @override
  Future<List<TtsVoice>> koreanVoices() async {
    await _configure();
    if (_voices != null && _voices!.isNotEmpty) return _voices!;
    // 브라우저는 음성 목록을 비동기로 불러오므로 잠시 기다리며 다시 확인
    for (var i = 0; i < 15; i++) {
      try {
        final raw = await _tts.getVoices;
        final list = (raw as List? ?? const [])
            .whereType<Map>()
            .map((m) => TtsVoice(id: '${m['name'] ?? ''}', name: '${m['name'] ?? ''}', locale: '${m['locale'] ?? ''}'))
            .where((v) => v.isKorean && v.name.isNotEmpty)
            .toList();
        if (list.isNotEmpty) return _voices = list;
      } catch (_) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return _voices = const [];
  }

  Future<void> _applyStyle(SpeakStyle style) async {
    final voice = pickVoice(await koreanVoices(), style.gender, preferId: style.voiceId);
    if (voice != null && voice.name != _currentVoice) {
      await _tts.setVoice({'name': voice.name, 'locale': voice.locale});
      _currentVoice = voice.name;
    }
    // 원하는 성별의 목소리가 없으면 높낮이로 조금 보정
    var pitch = style.pitch;
    if (voice != null && style.gender != VoiceGender.auto && voice.gender != style.gender) {
      pitch *= style.gender == VoiceGender.male ? 0.85 : 1.1;
    }
    await _tts.setSpeechRate(_baseRate * style.rate);
    await _tts.setPitch(pitch);
  }

  @override
  Future<bool> speak(String text, {SpeakStyle style = const SpeakStyle()}) async {
    await _configure();
    if (!_available || text.trim().isEmpty) return false;

    await stop(); // 이전 읽기 중단
    final session = ++_session;
    try {
      await _applyStyle(style);
    } catch (_) {
      // 음성 지정에 실패해도 기본 음성으로 계속
    }

    final parts = style.sentencePause == null ? [text] : splitSentences(text);
    var ok = true;
    for (var i = 0; i < parts.length; i++) {
      if (session != _session) return ok; // 중간에 멈춤
      ok = await _speakOne(parts[i]) && ok;
      if (i < parts.length - 1 && style.sentencePause != null) {
        await Future<void>.delayed(style.sentencePause!);
      }
    }
    return ok;
  }

  Future<bool> _speakOne(String sentence) async {
    final done = Completer<bool>();
    _utterance = done;
    try {
      await _tts.speak(sentence);
    } catch (_) {
      _finishUtterance(false);
    }
    // 완료 이벤트가 오지 않는 환경을 대비한 안전장치 (글자 수에 비례)
    return done.future.timeout(
      Duration(milliseconds: 3000 + sentence.length * 250),
      onTimeout: () {
        _finishUtterance(true);
        return true;
      },
    );
  }

  @override
  Future<void> stop() async {
    _session++;
    if (_utterance == null) return;
    try {
      await _tts.stop();
    } catch (_) {}
    _finishUtterance(true);
  }

  void _finishUtterance(bool ok) {
    final c = _utterance;
    _utterance = null;
    if (c != null && !c.isCompleted) c.complete(ok);
  }
}
