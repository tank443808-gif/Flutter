import 'dart:async';

import 'package:flutter/material.dart';

import 'mock_ai.dart';
import 'models.dart';

/// 대화 화면의 진행 상태
enum ChatPhase {
  aiThinking('질문을 준비하고 있어요…'),
  aiSpeaking('AI가 말하고 있어요'),
  waiting('답변을 기다리고 있어요'),
  listening('듣고 있어요…'),
  analyzing('답변을 분석하고 있어요'),
  done('분석 완료');

  const ChatPhase(this.label);
  final String label;
}

/// 연습 1회분의 대화 진행을 관리한다.
/// 음성인식/음성합성/AI 응답은 현재 타이머 기반 시뮬레이션.
class PracticeController extends ChangeNotifier {
  PracticeController({required this.config, required this.voiceInputMode})
      : inputMode = config.inputMode,
        startedAt = DateTime.now();

  final PracticeConfig config;
  final VoiceInputMode voiceInputMode;
  final DateTime startedAt;
  final TextEditingController input = TextEditingController();

  InputMode inputMode;
  ChatPhase phase = ChatPhase.aiThinking;
  final List<ChatMessage> messages = [];
  final List<(String, String?)> _qa = [];
  int questionNo = 0; // 1부터 시작
  bool usedVoice = false;
  PracticeRecord? result;

  Timer? _listenTimer;
  bool _disposed = false;

  bool get canAnswer => phase == ChatPhase.waiting || phase == ChatPhase.listening;
  int get total => config.questionCount;
  int get answeredCount => _qa.where((e) => e.$2 != null).length;

  void start() => _askNext();

  Future<void> _askNext() async {
    final prev = _qa.isEmpty ? null : _qa.last.$2;
    _set(ChatPhase.aiThinking);
    await Future.delayed(const Duration(milliseconds: 900));
    if (_disposed || phase != ChatPhase.aiThinking) return;

    final q = MockAi.question(config, questionNo, prev);
    questionNo++;
    messages.add(ChatMessage(isAi: true, text: q));
    _set(ChatPhase.aiSpeaking);

    // AI 음성 재생 시간 시뮬레이션
    await Future.delayed(const Duration(milliseconds: 1400));
    if (_disposed || phase != ChatPhase.aiSpeaking) return;
    _set(ChatPhase.waiting);

    if (inputMode == InputMode.voice && voiceInputMode == VoiceInputMode.auto) {
      startListening(autoStop: true);
    }
  }

  // ── 음성 입력 (시뮬레이션) ──
  void toggleMic() {
    if (phase == ChatPhase.listening) {
      stopListening();
    } else if (phase == ChatPhase.waiting) {
      startListening();
    }
  }

  void startListening({bool autoStop = false}) {
    usedVoice = true;
    input.clear();
    _set(ChatPhase.listening);
    final words = MockAi.sampleAnswer(config.type).split(' ');
    var i = 0;
    _listenTimer?.cancel();
    _listenTimer = Timer.periodic(const Duration(milliseconds: 220), (t) {
      if (i < words.length) {
        input.text = words.take(++i).join(' ');
        notifyListeners();
      } else if (autoStop) {
        stopListening(); // 발화 종료 감지 흉내
      }
    });
  }

  /// 인식 종료 → 인식된 텍스트를 확인/수정할 수 있는 상태로
  void stopListening() {
    _listenTimer?.cancel();
    _set(ChatPhase.waiting);
  }

  /// 음성 입력 취소 → 인식 내용 폐기
  void cancelListening() {
    _listenTimer?.cancel();
    input.clear();
    _set(ChatPhase.waiting);
  }

  /// 사용자가 인식 텍스트를 직접 수정할 때 (제출 버튼 활성화 갱신)
  void onInputEdited() => notifyListeners();

  void switchInputMode(InputMode mode) {
    if (phase == ChatPhase.listening) cancelListening();
    inputMode = mode;
    notifyListeners();
  }

  // ── 답변 제출 / 건너뛰기 ──
  void submit() {
    final text = input.text.trim();
    if (text.isEmpty || !canAnswer) return;
    _listenTimer?.cancel();
    messages.add(ChatMessage(isAi: false, text: text));
    _qa.add((messages.lastWhere((m) => m.isAi).text, text));
    input.clear();
    _next();
  }

  void skip() {
    if (!canAnswer) return;
    _listenTimer?.cancel();
    input.clear();
    messages.add(const ChatMessage(isAi: false, text: '(건너뜀)'));
    _qa.add((messages.lastWhere((m) => m.isAi).text, null));
    _next();
  }

  void _next() {
    if (questionNo >= total) {
      finish();
    } else {
      _askNext();
    }
  }

  /// 연습 종료 → 지금까지의 대화로 분석
  Future<void> finish() async {
    if (phase == ChatPhase.analyzing || phase == ChatPhase.done) return;
    _listenTimer?.cancel();
    _set(ChatPhase.analyzing);
    await Future.delayed(const Duration(milliseconds: 1800));
    if (_disposed) return;
    result = MockAi.evaluate(config: config, qa: _qa, startedAt: startedAt, usedVoice: usedVoice);
    _set(ChatPhase.done);
  }

  void _set(ChatPhase p) {
    phase = p;
    if (!_disposed) notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _listenTimer?.cancel();
    input.dispose();
    super.dispose();
  }
}
