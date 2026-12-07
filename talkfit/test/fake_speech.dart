import 'dart:async';

import 'package:talkfit/speech/speech_service.dart';

/// 테스트용 음성 인식: 정해진 문장을 단어 단위로 흘려보낸다.
class FakeSpeech implements SpeechService {
  FakeSpeech({this.sentence = '저는 캐시를 도입해 응답 시간을 40퍼센트 줄였습니다', this.readyFailure, this.startFailure});

  final String sentence;
  final SpeechFailure? readyFailure;
  final SpeechFailure? startFailure;

  Timer? _timer;
  int startCount = 0;

  @override
  Future<SpeechFailure?> ensureReady() async => readyFailure;

  @override
  Future<void> start({
    required void Function(String words, bool isFinal) onResult,
    required void Function() onDone,
    required void Function(SpeechFailure failure) onError,
    required Duration pauseFor,
  }) async {
    startCount++;
    if (startFailure != null) {
      scheduleMicrotask(() => onError(startFailure!));
      return;
    }
    final words = sentence.split(' ');
    var i = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      i++;
      final done = i >= words.length;
      onResult(words.take(i).join(' '), done);
      if (done) {
        t.cancel();
        onDone();
      }
    });
  }

  @override
  Future<void> stop() async => _timer?.cancel();

  @override
  Future<void> cancel() async => _timer?.cancel();
}
