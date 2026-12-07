import 'dart:async';

import 'package:talkfit/speech/tts_service.dart';

/// 테스트용 음성 출력: 실제 소리 없이 [duration] 동안 읽는 척한다.
class FakeTts implements TtsService {
  FakeTts({this.duration = const Duration(milliseconds: 1400), this.voices = const []});

  final Duration duration;
  final List<TtsVoice> voices;
  final List<String> spoken = [];
  final List<SpeakStyle> styles = [];
  Completer<bool>? _current;
  Timer? _timer;

  @override
  String get providerLabel => '테스트 음성';

  @override
  String? get lastError => null;

  @override
  Future<List<TtsVoice>> koreanVoices() async => voices;

  @override
  Future<bool> speak(String text, {SpeakStyle style = const SpeakStyle()}) {
    spoken.add(text);
    styles.add(style);
    final c = Completer<bool>();
    _current = c;
    _timer = Timer(duration, () {
      if (!c.isCompleted) c.complete(true);
    });
    return c.future;
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    final c = _current;
    if (c != null && !c.isCompleted) c.complete(true);
  }
}
