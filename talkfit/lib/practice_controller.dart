import 'package:flutter/material.dart';

import 'ai/ai_coach.dart';
import 'models.dart';
import 'speech/speech_service.dart';
import 'speech/tts_service.dart';

/// 대화 화면의 진행 상태
enum ChatPhase {
  aiThinking('질문을 준비하고 있어요…'),
  aiSpeaking('AI가 말하고 있어요'),
  waiting('답변을 기다리고 있어요'),
  preparingMic('마이크를 준비하고 있어요…'),
  listening('듣고 있어요…'),
  analyzing('답변을 분석하고 있어요'),
  error('문제가 발생했어요'),
  done('분석 완료');

  const ChatPhase(this.label);
  final String label;
}

/// 오류가 난 단계 (다시 시도할 동작을 정하기 위해)
enum ErrorStage { question, evaluation }

/// 연습 1회분의 대화 진행을 관리한다.
/// 질문 생성과 최종 평가는 [AiCoach], 음성 인식은 [SpeechService] 가 담당한다.
/// AI 질문은 [TtsService] 로 소리 내어 읽는다.
class PracticeController extends ChangeNotifier {
  PracticeController({
    required this.config,
    required this.voiceInputMode,
    required this.coach,
    required this.speech,
    required this.tts,
    this.voiceOutput = true,
    this.voiceStyle = const SpeakStyle(),
  }) : inputMode = config.inputMode,
       startedAt = DateTime.now();

  final PracticeConfig config;
  final VoiceInputMode voiceInputMode;
  final AiCoach coach;
  final SpeechService speech;
  final TtsService tts;

  /// AI 질문을 음성으로 읽을지 (설정)
  final bool voiceOutput;

  /// 목소리·말투 (면접관 성별, 속도 등)
  final SpeakStyle voiceStyle;
  final DateTime startedAt;
  final TextEditingController input = TextEditingController();

  InputMode inputMode;
  ChatPhase phase = ChatPhase.aiThinking;
  final List<ChatMessage> messages = [];
  final List<QaTurn> _qa = [];

  /// 답변마다 미리 시작한 AI 분석 (연습이 끝날 때 대기 시간을 줄이기 위해)
  final List<Future<AnswerReview>?> _reviews = [];
  int _reviewsDone = 0;

  /// 분석이 끝난 답변 수 / 전체 질문 수 (분석 화면 진행 표시용)
  int get reviewsDone => _reviewsDone;
  int get reviewsTotal => _qa.length;
  int questionNo = 0; // 1부터 시작
  bool usedVoice = false;
  PracticeRecord? result;

  /// 오류 상태일 때의 안내 문구와 단계
  String? errorMessage;
  ErrorStage? errorStage;

  /// 음성 인식 관련 안내 (권한 없음, 인식 실패 등)
  String? speechNotice;

  /// 음성 인식 시작 전에 이미 입력돼 있던 텍스트
  String _prefix = '';
  bool _disposed = false;

  bool get canAnswer => phase == ChatPhase.waiting || phase == ChatPhase.listening;
  int get total => config.questionCount;
  int get answeredCount => _qa.where((e) => e.$2 != null).length;

  void start() => _askNext();

  Future<void> _askNext() async {
    _set(ChatPhase.aiThinking);
    final String q;
    try {
      q = await coach.nextQuestion(config, List.unmodifiable(_qa), questionNo);
    } catch (e) {
      if (_disposed || phase != ChatPhase.aiThinking) return;
      _fail(ErrorStage.question, e);
      return;
    }
    if (_disposed || phase != ChatPhase.aiThinking) return; // 그 사이 연습 종료됨

    questionNo++;
    messages.add(ChatMessage(isAi: true, text: q));
    _set(ChatPhase.aiSpeaking);

    // AI 음성 응답: 다 읽을 때까지(또는 사용자가 건너뛸 때까지) 기다린다.
    // 자동 입력 모드에서 AI 목소리가 녹음되지 않도록 읽기가 끝난 뒤 듣기를 시작한다.
    if (voiceOutput) await tts.speak(q, style: voiceStyle);
    if (_disposed || phase != ChatPhase.aiSpeaking) return;
    _set(ChatPhase.waiting);

    if (inputMode == InputMode.voice && voiceInputMode == VoiceInputMode.auto) {
      startListening(autoStop: true);
    }
  }

  // ── 음성 입력 ──
  void toggleMic() {
    if (phase == ChatPhase.listening) {
      stopListening();
    } else if (phase == ChatPhase.waiting) {
      startListening();
    }
  }

  /// 음성 인식 시작.
  /// 이미 입력된 텍스트가 있으면 그 뒤에 이어 붙인다(여러 번 나눠 말하기 가능).
  /// [autoStop] 이면 말이 끝났다고 판단될 때(짧은 침묵) 자동으로 종료한다.
  Future<void> startListening({bool autoStop = false}) async {
    if (phase != ChatPhase.waiting) return;
    speechNotice = null;
    _set(ChatPhase.preparingMic);

    final failure = await speech.ensureReady();
    if (_disposed || phase != ChatPhase.preparingMic) return;
    if (failure != null) {
      _speechFailed(failure);
      return;
    }

    _prefix = input.text.trim();
    usedVoice = true;
    _set(ChatPhase.listening);
    try {
      await speech.start(
        pauseFor: autoStop ? const Duration(seconds: 2) : const Duration(seconds: 8),
        onResult: (words, isFinal) {
          if (_disposed) return;
          input.text = [_prefix, words.trim()].where((s) => s.isNotEmpty).join(' ');
          notifyListeners();
        },
        onDone: () {
          if (!_disposed && phase == ChatPhase.listening) _set(ChatPhase.waiting);
        },
        onError: (f) {
          if (!_disposed) _speechFailed(f);
        },
      );
    } catch (_) {
      if (!_disposed) {
        _speechFailed(const SpeechFailure(SpeechFailureKind.other, '음성 인식을 시작하지 못했어요. 다시 시도해 주세요.'));
      }
    }
  }

  /// 인식 종료 → 인식된 텍스트를 확인/수정할 수 있는 상태로
  void stopListening() {
    if (phase != ChatPhase.listening) return;
    speech.stop();
    _set(ChatPhase.waiting);
  }

  /// 음성 입력 취소 → 이번에 인식한 내용만 버리고 이전 입력은 유지
  void cancelListening() {
    if (phase != ChatPhase.listening && phase != ChatPhase.preparingMic) return;
    speech.cancel();
    input.text = _prefix;
    _set(ChatPhase.waiting);
  }

  void _speechFailed(SpeechFailure f) {
    speechNotice = f.message;
    if (f.blocksVoice) inputMode = InputMode.text; // 음성을 쓸 수 없으면 텍스트 입력으로 전환
    if (phase == ChatPhase.listening || phase == ChatPhase.preparingMic) {
      speech.cancel();
      _set(ChatPhase.waiting);
    } else {
      notifyListeners();
    }
  }

  /// 사용자가 인식 텍스트를 직접 수정할 때 (제출 버튼 활성화 갱신)
  void onInputEdited() => notifyListeners();

  void switchInputMode(InputMode mode) {
    if (phase == ChatPhase.listening || phase == ChatPhase.preparingMic) cancelListening();
    inputMode = mode;
    speechNotice = null;
    notifyListeners();
  }

  void _stopSpeechForNext() {
    if (phase == ChatPhase.listening || phase == ChatPhase.preparingMic) speech.cancel();
    if (phase == ChatPhase.aiSpeaking) tts.stop();
    speechNotice = null;
  }

  // ── 답변 제출 / 건너뛰기 ──
  void submit() {
    final text = input.text.trim();
    if (text.isEmpty || !canAnswer) return;
    _stopSpeechForNext();
    messages.add(ChatMessage(isAi: false, text: text));
    _qa.add((messages.lastWhere((m) => m.isAi).text, text));
    _startReview();
    input.clear();
    _next();
  }

  void skip() {
    if (!canAnswer) return;
    _stopSpeechForNext();
    input.clear();
    messages.add(const ChatMessage(isAi: false, text: '(건너뜀)'));
    _qa.add((messages.lastWhere((m) => m.isAi).text, null));
    _startReview();
    _next();
  }

  /// 방금 낸 답변의 분석을 뒤에서 바로 시작한다 (사용자가 다음 질문에 답하는 동안 진행).
  void _startReview() {
    final index = _qa.length - 1;
    final future = coach.reviewAnswer(config, List.unmodifiable(_qa), index);
    _reviews.add(future);
    future.then(
      (_) => _markReviewed(),
      onError: (_) => _markReviewed(), // 실패한 분석은 마지막에 다시 시도
    );
  }

  void _markReviewed() {
    _reviewsDone++;
    if (phase == ChatPhase.analyzing) notifyListeners();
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
    _stopSpeechForNext();
    _set(ChatPhase.analyzing);
    try {
      result = await coach.evaluate(
        config: config,
        pending: List.unmodifiable(_reviews),
        qa: List.unmodifiable(_qa),
        startedAt: startedAt,
        usedVoice: usedVoice,
      );
    } catch (e) {
      if (_disposed) return;
      _fail(ErrorStage.evaluation, e); // 대화 기록은 유지되므로 다시 분석 가능
      return;
    }
    if (_disposed) return;
    _set(ChatPhase.done);
  }

  /// 오류가 난 단계부터 다시 시도
  // ── AI 음성 ──

  /// AI 질문 읽기를 건너뛰고 바로 답변하기
  void skipSpeaking() {
    if (phase == ChatPhase.aiSpeaking) tts.stop();
  }

  /// 마지막 AI 질문 다시 듣기 (답변 대기 중에만)
  Future<void> replayQuestion() async {
    if (phase != ChatPhase.waiting || messages.isEmpty) return;
    final q = messages.lastWhere((m) => m.isAi, orElse: () => const ChatMessage(isAi: true, text: '')).text;
    if (q.isEmpty) return;
    _set(ChatPhase.aiSpeaking);
    await tts.speak(q, style: voiceStyle);
    if (!_disposed && phase == ChatPhase.aiSpeaking) _set(ChatPhase.waiting);
  }

  void retry() {
    if (phase != ChatPhase.error) return;
    final stage = errorStage;
    errorMessage = null;
    errorStage = null;
    if (stage == ErrorStage.evaluation) {
      finish();
    } else {
      _askNext();
    }
  }

  void _fail(ErrorStage stage, Object e) {
    errorStage = stage;
    errorMessage = e.toString().replaceFirst('Exception: ', '');
    _set(ChatPhase.error);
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
    if (phase == ChatPhase.listening || phase == ChatPhase.preparingMic) speech.cancel();
    if (phase == ChatPhase.aiSpeaking) tts.stop();
    _disposed = true;
    input.dispose();
    super.dispose();
  }
}
