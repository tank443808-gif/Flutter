import 'dart:async';

import 'package:flutter/material.dart';

import '../ai/ai_coach.dart';
import '../speech/speech_service.dart';
import '../speech/tts_service.dart';
import '../app_state.dart';
import '../models.dart';
import '../practice_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key, required this.config});
  final PracticeConfig config;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  late final PracticeController _c;
  final _scroll = ScrollController();
  late final Timer _clock;
  int _lastMsgCount = 0;

  @override
  void initState() {
    super.initState();
    _c = PracticeController(
      config: widget.config,
      voiceInputMode: AppScope.read(context).voiceInputMode,
      coach: AiCoach.instance,
      speech: SpeechService.instance,
      tts: TtsService.instance,
      voiceOutput: AppScope.read(context).aiVoice,
      voiceStyle: AppState.voiceStyleFor(widget.config),
    )..addListener(_onChange);
    _c.start();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  void _onChange() {
    if (_c.phase == ChatPhase.done && _c.result != null) {
      final app = AppScope.read(context);
      if (app.isLoggedIn) app.saveRecord(_c.result!); // 로그인 사용자는 자동 저장
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ResultScreen(record: _c.result!)));
      return;
    }
    if (_c.messages.length != _lastMsgCount) {
      _lastMsgCount = _c.messages.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _clock.cancel();
    _c.removeListener(_onChange);
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _confirmEnd() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('연습을 종료할까요?'),
        content: Text('지금까지 답변한 ${_c.answeredCount}개의 질문으로 분석을 진행합니다.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('계속 연습')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('종료하고 분석')),
        ],
      ),
    );
    if (ok == true) _c.finish();
  }

  Future<void> _confirmLeave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('연습을 나갈까요?'),
        content: const Text('분석 없이 나가면 이번 연습 내용은 저장되지 않습니다.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: TalkColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('나가기'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final elapsed = DateTime.now().difference(_c.startedAt);
        final mm = elapsed.inMinutes.toString().padLeft(2, '0');
        final ss = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
        final evalError = _c.phase == ChatPhase.error && _c.errorStage == ErrorStage.evaluation;
        final questionError = _c.phase == ChatPhase.error && _c.errorStage == ErrorStage.question;
        final analyzing = _c.phase == ChatPhase.analyzing || _c.phase == ChatPhase.done || evalError;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !analyzing) _confirmLeave();
          },
          child: Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  IconTile(icon: _c.config.type.icon, size: 34),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_c.config.type.label} 연습', style: const TextStyle(fontSize: 16)),
                        Text(
                          '질문 ${_c.questionNo.clamp(1, _c.total)} / ${_c.total} · $mm:$ss',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: OutlinedButton.icon(
                    onPressed: analyzing ? null : _confirmEnd,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TalkColors.danger,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: const Text('연습 종료'),
                  ),
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _c.answeredCount / _c.total.clamp(1, 99),
                  minHeight: 3,
                  backgroundColor: TalkColors.border,
                ),
              ),
            ),
            body: evalError
                ? _ErrorView(
                    title: '분석에 실패했어요',
                    message: _c.errorMessage ?? '',
                    note: '대화 내용은 그대로 남아 있어요. 다시 분석할 수 있어요.',
                    retryLabel: '다시 분석하기',
                    onRetry: _c.retry,
                    onLeave: _confirmLeave,
                  )
                : analyzing
                ? _AnalyzingView(controller: _c)
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        children: [
                          if (!_c.coach.isLive) const _DemoBanner(),
                          _AvatarHeader(controller: _c),
                          Expanded(
                            child: _MessageList(controller: _c, scroll: _scroll),
                          ),
                          if (questionError) _InlineError(message: _c.errorMessage ?? '', onRetry: _c.retry),
                          _InputArea(controller: _c),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

/// 중앙 AI 아바타 + 현재 상태
class _AvatarHeader extends StatelessWidget {
  const _AvatarHeader({required this.controller});
  final PracticeController controller;

  @override
  Widget build(BuildContext context) {
    final phase = controller.phase;
    final speaking = phase == ChatPhase.aiSpeaking;
    final listening = phase == ChatPhase.listening;
    final compact = MediaQuery.sizeOf(context).height < 700;
    final size = compact ? 64.0 : 88.0;

    final statusColor = listening
        ? TalkColors.primary
        : phase == ChatPhase.waiting
        ? TalkColors.success
        : TalkColors.accent;
    final statusIcon = switch (phase) {
      ChatPhase.aiSpeaking => Icons.volume_up_rounded,
      ChatPhase.listening => Icons.graphic_eq_rounded,
      ChatPhase.waiting => Icons.edit_note_rounded,
      _ => Icons.more_horiz_rounded,
    };

    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 12 : 20),
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: speaking ? TalkColors.gradient : null,
              color: speaking ? null : TalkColors.border,
              boxShadow: speaking
                  ? [BoxShadow(color: TalkColors.accent.withValues(alpha: 0.25), blurRadius: 20, spreadRadius: 2)]
                  : null,
            ),
            child: Container(
              width: size,
              height: size,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: TalkColors.accentSoft),
              child: Icon(Icons.face_6_rounded, size: size * 0.6, color: TalkColors.accent),
            ),
          ),
          const SizedBox(height: 10),
          Text('AI ${controller.config.type.aiRole}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (phase == ChatPhase.aiThinking)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2, color: TalkColors.accent),
                  )
                else
                  Icon(statusIcon, size: 15, color: statusColor),
                const SizedBox(width: 6),
                Text(
                  phase.label,
                  style: TextStyle(color: statusColor, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (controller.voiceOutput) ...[
            const SizedBox(height: 4),
            SizedBox(
              height: 32,
              child: speaking
                  ? TextButton.icon(
                      onPressed: controller.skipSpeaking,
                      icon: const Icon(Icons.skip_next_rounded, size: 18),
                      label: const Text('음성 건너뛰기'),
                      style: TextButton.styleFrom(foregroundColor: TalkColors.textSecondary),
                    )
                  : phase == ChatPhase.waiting
                  ? TextButton.icon(
                      onPressed: controller.replayQuestion,
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: const Text('질문 다시 듣기'),
                      style: TextButton.styleFrom(foregroundColor: TalkColors.accent),
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({required this.controller, required this.scroll});
  final PracticeController controller;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final msgs = controller.messages;
    final maxW = MediaQuery.sizeOf(context).width.clamp(0, 760) * 0.78;

    return ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: msgs.length,
      itemBuilder: (context, i) {
        final m = msgs[i];
        final skipped = !m.isAi && m.text == '(건너뜀)';
        return Align(
          alignment: m.isAi ? Alignment.centerLeft : Alignment.centerRight,
          child: Column(
            crossAxisAlignment: m.isAi ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 4, right: 4),
                child: Text(
                  m.isAi ? 'AI ${controller.config.type.aiRole}' : '나',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: m.isAi ? TalkColors.accent : TalkColors.textSecondary,
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                constraints: BoxConstraints(maxWidth: maxW.toDouble()),
                decoration: BoxDecoration(
                  color: m.isAi ? TalkColors.card : (skipped ? TalkColors.border : TalkColors.primary),
                  border: m.isAi ? Border.all(color: TalkColors.border) : null,
                  boxShadow: m.isAi ? TalkColors.shadow : null,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(m.isAi ? 4 : 16),
                    topRight: Radius.circular(m.isAi ? 16 : 4),
                    bottomLeft: const Radius.circular(16),
                    bottomRight: const Radius.circular(16),
                  ),
                ),
                child: Text(
                  m.text,
                  style: TextStyle(
                    color: m.isAi || skipped ? TalkColors.text : Colors.white,
                    height: 1.5,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 하단 입력 영역: 큰 마이크 버튼, 인식 텍스트 확인·수정, 제출/건너뛰기
class _InputArea extends StatelessWidget {
  const _InputArea({required this.controller});
  final PracticeController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final listening = c.phase == ChatPhase.listening;
    final preparing = c.phase == ChatPhase.preparingMic;
    final voice = c.inputMode == InputMode.voice;
    final canSubmit = c.canAnswer && !listening && c.input.text.trim().isNotEmpty;

    final submit = FilledButton.icon(
      onPressed: canSubmit ? c.submit : null,
      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14)),
      icon: const Icon(Icons.send_rounded, size: 18),
      label: const Text('답변 제출'),
    );

    return Container(
      decoration: const BoxDecoration(
        color: TalkColors.card,
        border: Border(top: BorderSide(color: TalkColors.border)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(TalkRadius.card + 4)),
        boxShadow: TalkColors.shadow,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    voice ? (listening ? '인식된 답변' : '음성 답변') : '텍스트 답변',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const Spacer(),
                  SegmentedButton<InputMode>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity(horizontal: -2, vertical: -3),
                      textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                    segments: const [
                      ButtonSegment(value: InputMode.voice, icon: Icon(Icons.mic_rounded, size: 16), label: Text('음성')),
                      ButtonSegment(
                        value: InputMode.text,
                        icon: Icon(Icons.keyboard_rounded, size: 16),
                        label: Text('텍스트'),
                      ),
                    ],
                    selected: {c.inputMode},
                    onSelectionChanged: (s) => c.switchInputMode(s.first),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: c.input,
                enabled: c.canAnswer,
                readOnly: listening,
                minLines: voice ? 2 : 3,
                maxLines: 4,
                onChanged: (_) => c.onInputEdited(),
                decoration: InputDecoration(
                  hintText: !c.canAnswer
                      ? 'AI의 질문이 끝나면 답변할 수 있어요'
                      : voice
                      ? (listening ? '인식 중…' : '마이크를 눌러 말하거나 직접 입력하세요. 인식된 내용은 수정할 수 있어요.')
                      : '답변을 입력하세요',
                  fillColor: listening ? TalkColors.primarySoft : TalkColors.background,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(TalkRadius.button),
                    borderSide: BorderSide(color: listening ? TalkColors.primary : TalkColors.border),
                  ),
                ),
              ),
              if (c.speechNotice case final notice?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.mic_off_rounded, size: 16, color: TalkColors.warning),
                      const SizedBox(width: 6),
                      Expanded(child: Text(notice, style: const TextStyle(fontSize: 12.5, height: 1.4))),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              if (voice)
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: listening || preparing
                            ? TextButton(
                                onPressed: c.cancelListening,
                                style: TextButton.styleFrom(foregroundColor: TalkColors.textSecondary),
                                child: const Text('취소'),
                              )
                            : TextButton(
                                onPressed: c.canAnswer ? c.skip : null,
                                style: TextButton.styleFrom(foregroundColor: TalkColors.textSecondary),
                                child: const Text('건너뛰기'),
                              ),
                      ),
                    ),
                    _MicButton(listening: listening, preparing: preparing, onTap: c.canAnswer ? c.toggleMic : null),
                    Expanded(
                      child: Align(alignment: Alignment.centerRight, child: submit),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    TextButton(
                      onPressed: c.canAnswer ? c.skip : null,
                      style: TextButton.styleFrom(foregroundColor: TalkColors.textSecondary),
                      child: const Text('건너뛰기'),
                    ),
                    const Spacer(),
                    submit,
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 크고 직관적인 마이크 버튼 (터치 영역 72px)
class _MicButton extends StatelessWidget {
  const _MicButton({required this.listening, required this.preparing, required this.onTap});
  final bool listening;
  final bool preparing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null || preparing;
    return Semantics(
      button: true,
      label: listening ? '음성 인식 종료' : '음성 인식 시작',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: !enabled ? TalkColors.border : (listening ? TalkColors.accent : TalkColors.primary),
                  boxShadow: enabled
                      ? [
                          BoxShadow(
                            color: (listening ? TalkColors.accent : TalkColors.primary).withValues(alpha: 0.3),
                            blurRadius: listening ? 24 : 14,
                            spreadRadius: listening ? 6 : 0,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: preparing
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : Icon(
                        listening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 34,
                        color: enabled ? Colors.white : TalkColors.textSecondary,
                      ),
              ),
              const SizedBox(height: 6),
              Text(
                preparing ? '준비 중' : (listening ? '인식 종료' : '말하기'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: listening ? TalkColors.accent : (enabled ? TalkColors.text : TalkColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// API 키 없이 실행 중일 때 안내
class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: TalkColors.warningSoft, borderRadius: BorderRadius.circular(TalkRadius.button)),
      child: const Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: TalkColors.warning),
          SizedBox(width: 8),
          Expanded(child: Text('데모 모드: API 키가 없어 미리 정해진 질문으로 진행돼요.', style: TextStyle(fontSize: 12.5, height: 1.4))),
        ],
      ),
    );
  }
}

/// 질문 생성 중 오류 → 대화 아래에 안내 + 다시 시도
class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: TalkColors.danger.withValues(alpha: 0.08),
        border: Border.all(color: TalkColors.danger.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(TalkRadius.button),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: TalkColors.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 13, height: 1.4))),
          TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}

/// 분석 실패 화면
class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.title,
    required this.message,
    required this.note,
    required this.retryLabel,
    required this.onRetry,
    required this.onLeave,
  });
  final String title, message, note, retryLabel;
  final VoidCallback onRetry, onLeave;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: BrandCard(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const IconTile(icon: Icons.cloud_off_rounded, color: TalkColors.danger, size: 64),
                const SizedBox(height: 18),
                Text(title, style: t.titleMedium),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center, style: const TextStyle(height: 1.5)),
                const SizedBox(height: 6),
                Text(note, textAlign: TextAlign.center, style: t.bodySmall),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(retryLabel),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: onLeave, child: const Text('저장하지 않고 나가기')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnalyzingView extends StatelessWidget {
  const _AnalyzingView({required this.controller});
  final PracticeController controller;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: BrandCard(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(gradient: TalkColors.gradient, shape: BoxShape.circle),
                child: const Icon(Icons.auto_awesome, color: Colors.white, size: 34),
              ),
              const SizedBox(height: 20),
              Text('AI가 답변을 분석하고 있어요', style: t.titleMedium),
              const SizedBox(height: 6),
              Text(
                controller.reviewsTotal == 0 || controller.reviewsDone >= controller.reviewsTotal
                    ? '답변 분석을 마치고 종합 결과를 정리하고 있어요.'
                    : '답변 분석 ${controller.reviewsDone} / ${controller.reviewsTotal} 완료 · 나머지를 분석하고 있어요.',
                style: t.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 200,
                child: LinearProgressIndicator(
                  color: TalkColors.accent,
                  minHeight: 4,
                  // 답변 분석 진행률 (모두 끝나면 종합 정리 중 → 움직이는 막대)
                  value: controller.reviewsTotal == 0 || controller.reviewsDone >= controller.reviewsTotal
                      ? null
                      : controller.reviewsDone / controller.reviewsTotal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
