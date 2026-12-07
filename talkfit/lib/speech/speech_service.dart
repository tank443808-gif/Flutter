import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// 음성 인식 실패 종류 (안내 문구와 대응 방법이 다르다)
enum SpeechFailureKind { unavailable, permission, noSpeech, other }

class SpeechFailure {
  const SpeechFailure(this.kind, this.message);
  final SpeechFailureKind kind;
  final String message;

  /// 이 환경에서 음성 입력을 계속 쓸 수 없는 오류인지 (텍스트 입력으로 전환)
  bool get blocksVoice => kind == SpeechFailureKind.unavailable || kind == SpeechFailureKind.permission;
}

/// 음성 인식(STT) 추상화. 테스트에서는 가짜 구현으로 바꿔 끼운다.
abstract class SpeechService {
  /// 앱 전체에서 쓰는 인스턴스 (테스트에서 교체 가능)
  static SpeechService instance = DeviceSpeechService();

  /// 처음 한 번 초기화(마이크 권한 요청 포함). 실패하면 [SpeechFailure] 반환.
  Future<SpeechFailure?> ensureReady();

  /// 인식 시작. [onResult] 는 인식 중간/최종 결과마다, [onDone] 은 인식이 끝나면 한 번 호출된다.
  Future<void> start({
    required void Function(String words, bool isFinal) onResult,
    required void Function() onDone,
    required void Function(SpeechFailure failure) onError,
    required Duration pauseFor,
  });

  /// 인식 종료 (지금까지 인식한 내용 유지)
  Future<void> stop();

  /// 인식 취소 (결과 버림)
  Future<void> cancel();
}

/// 기기/브라우저의 음성 인식을 사용하는 구현 (speech_to_text 패키지)
/// - 웹: 브라우저 Web Speech API (Chrome, Edge 권장)
/// - Android/iOS/macOS/Windows: 각 OS 음성 인식
class DeviceSpeechService implements SpeechService {
  final SpeechToText _stt = SpeechToText();
  bool _initialized = false;
  SpeechFailure? _initFailure;

  // 현재 인식 세션의 콜백 (이전 세션의 늦은 이벤트는 무시)
  int _session = 0;
  int _doneSession = -1;
  void Function()? _onDone;
  void Function(SpeechFailure)? _onError;

  /// 웹은 BCP-47(ko-KR), 그 외 플랫폼은 ko_KR 형식을 쓴다.
  static const _koreanWeb = 'ko-KR';
  static const _koreanNative = 'ko_KR';

  @override
  Future<SpeechFailure?> ensureReady() async {
    if (_initialized) return _initFailure;
    _initialized = true;
    try {
      final ok = await _stt.initialize(onStatus: _handleStatus, onError: _handleError);
      if (!ok) {
        _initFailure = const SpeechFailure(
          SpeechFailureKind.unavailable,
          '이 기기(브라우저)에서는 음성 인식을 사용할 수 없어요. 텍스트로 답변해 주세요.',
        );
      }
    } catch (_) {
      _initFailure = const SpeechFailure(SpeechFailureKind.unavailable, '음성 인식을 시작하지 못했어요. 텍스트로 답변해 주세요.');
    }
    // 권한이 거부되면 initialize 가 false 를 돌려줄 수 있다 → 다음 시도에서 다시 확인
    if (_initFailure != null) _initialized = false;
    return _initFailure;
  }

  @override
  Future<void> start({
    required void Function(String words, bool isFinal) onResult,
    required void Function() onDone,
    required void Function(SpeechFailure failure) onError,
    required Duration pauseFor,
  }) async {
    final session = ++_session;
    _onDone = onDone;
    _onError = onError;
    await _stt.listen(
      onResult: (r) {
        if (session == _session) onResult(r.recognizedWords, r.finalResult);
      },
      listenOptions: SpeechListenOptions(
        localeId: kIsWeb ? _koreanWeb : _koreanNative,
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
        pauseFor: pauseFor,
        listenFor: const Duration(minutes: 3),
      ),
    );
  }

  @override
  Future<void> stop() => _stt.stop();

  @override
  Future<void> cancel() async {
    _session++; // 이후 결과 무시
    await _stt.cancel();
  }

  void _handleStatus(String status) {
    if ((status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus) && _doneSession != _session) {
      _doneSession = _session;
      _onDone?.call();
    }
  }

  void _handleError(SpeechRecognitionError e) {
    _onError?.call(_toFailure(e.errorMsg));
  }

  /// 플랫폼별 오류 코드를 사용자 안내로 변환
  static SpeechFailure _toFailure(String code) {
    final c = code.toLowerCase();
    if (c.contains('not-allowed') || c.contains('permission') || c.contains('service-not-allowed')) {
      return const SpeechFailure(
        SpeechFailureKind.permission,
        '마이크 권한이 필요해요. 브라우저 주소창 왼쪽의 자물쇠(사이트 설정)에서 마이크를 허용한 뒤 다시 시도해 주세요.',
      );
    }
    if (c.contains('no-speech') || c.contains('no_match') || c.contains('speech_timeout')) {
      return const SpeechFailure(SpeechFailureKind.noSpeech, '음성이 인식되지 않았어요. 다시 말하거나 직접 입력해 주세요.');
    }
    if (c.contains('audio-capture') || c.contains('error_audio')) {
      return const SpeechFailure(SpeechFailureKind.permission, '마이크를 찾을 수 없어요. 마이크 연결을 확인해 주세요.');
    }
    if (c.contains('not supported') || c.contains('speech_not_supported') || c.contains('language-not-supported')) {
      return const SpeechFailure(SpeechFailureKind.unavailable, '이 환경에서는 한국어 음성 인식을 지원하지 않아요. 텍스트로 답변해 주세요.');
    }
    if (c.contains('network')) {
      return const SpeechFailure(SpeechFailureKind.other, '음성 인식 중 네트워크 오류가 났어요. 다시 시도해 주세요.');
    }
    return SpeechFailure(SpeechFailureKind.other, '음성 인식에 실패했어요. 다시 시도해 주세요. (${jsonEncode(code)})');
  }
}
