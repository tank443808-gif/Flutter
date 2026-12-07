import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/voice_picker.dart';
import 'conversation_screen.dart';

/// 연습 설정: 빠른 연습(기본값) / 상세 설정
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.type});
  final PracticeType type;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const _recommended = {
    PracticeType.interview: ['백엔드 개발자', '마케팅 직무', '공기업 인성 면접', '자기소개'],
    PracticeType.presentation: ['팀 프로젝트 소개', '신제품 기획안', '졸업 작품 발표', '3분 자기소개'],
    PracticeType.conversation: ['취미 이야기', '여행', '첫 만남 스몰토크', '최근 본 영화'],
  };

  late PracticeConfig _config = AppScope.read(context).defaultConfig(widget.type);
  final _topic = TextEditingController();
  final _situation = TextEditingController();

  @override
  void dispose() {
    _topic.dispose();
    _situation.dispose();
    super.dispose();
  }

  void _start(PracticeConfig config) {
    AppScope.read(context).rememberVoice(config); // 다음 연습의 기본 목소리로 기억
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ConversationScreen(config: config)));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 960;

    final app = AppScope.of(context);
    final quickConfig = app.defaultConfig(widget.type);
    final quick = _QuickStartCard(
      type: widget.type,
      voiceLabel: app.aiVoice ? quickConfig.voiceLabel : '끔',
      onStart: () => _start(quickConfig),
    );
    final detail = _detailCard(context);

    return Scaffold(
      appBar: AppBar(title: Text('${widget.type.label} 연습 설정')),
      body: PageBody(
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: quick),
                const SizedBox(width: 20),
                Expanded(flex: 3, child: detail),
              ],
            )
          else ...[
            quick,
            const SizedBox(height: 16),
            detail,
          ],
        ],
      ),
    );
  }

  Widget _detailCard(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SectionCard(
      title: '상세 설정',
      icon: Icons.tune_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('추천값이 미리 적용되어 있어요. 필요한 항목만 바꿔 주세요.', style: t.bodySmall),
          _label('연습 분야'),
          SegmentedButton<PracticeType>(
            segments: [
              for (final p in PracticeType.values) ButtonSegment(value: p, label: Text(p.label), icon: Icon(p.icon)),
            ],
            selected: {_config.type},
            onSelectionChanged: (s) => setState(() => _config = _config.copyWith(type: s.first)),
          ),
          _label('연습 주제'),
          TextField(
            controller: _topic,
            decoration: const InputDecoration(hintText: '자유롭게 입력하거나 추천 주제를 선택하세요'),
            onChanged: (v) => setState(() => _config = _config.copyWith(topic: v)),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in _recommended[_config.type]!)
                ChoiceChip(
                  label: Text(r),
                  selected: _config.topic == r,
                  onSelected: (_) => setState(() {
                    _topic.text = r;
                    _config = _config.copyWith(topic: r);
                  }),
                ),
            ],
          ),
          _label('상황 설명 (선택)'),
          TextField(
            controller: _situation,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(hintText: '예) 신입 공채 1차 실무 면접, 면접관 2명'),
            onChanged: (v) => _config = _config.copyWith(situation: v),
          ),
          _label('난이도'),
          SegmentedButton<Difficulty>(
            segments: [for (final d in Difficulty.values) ButtonSegment(value: d, label: Text(d.label))],
            selected: {_config.difficulty},
            onSelectionChanged: (s) => setState(() => _config = _config.copyWith(difficulty: s.first)),
          ),
          _label('질문 수'),
          SegmentedButton<int>(
            segments: [
              for (final n in [3, 5, 10]) ButtonSegment(value: n, label: Text('$n개')),
            ],
            selected: {_config.questionCount},
            onSelectionChanged: (s) => setState(() => _config = _config.copyWith(questionCount: s.first)),
          ),
          _label('답변 방식'),
          SegmentedButton<InputMode>(
            segments: const [
              ButtonSegment(value: InputMode.voice, label: Text('음성'), icon: Icon(Icons.mic_rounded)),
              ButtonSegment(value: InputMode.text, label: Text('텍스트'), icon: Icon(Icons.keyboard_rounded)),
            ],
            selected: {_config.inputMode},
            onSelectionChanged: (s) => setState(() => _config = _config.copyWith(inputMode: s.first)),
          ),
          const SizedBox(height: 8),
          Text('AI는 음성과 텍스트로 함께 응답합니다. 연습 중에도 답변 방식을 바꿀 수 있어요.', style: t.bodySmall),
          _label(_config.type == PracticeType.interview ? '면접관 목소리' : '${_config.type.aiRole} 목소리'),
          if (AppScope.of(context).aiVoice)
            VoicePicker(
              gender: _config.voiceGender,
              voiceId: _config.voiceId,
              roleLabel: _config.type.aiRole,
              onChanged: (g, id, name) => setState(() => _config = _config.withVoice(g, id: id, name: name)),
            )
          else
            Text('AI 음성 응답이 꺼져 있어 질문을 텍스트로만 보여줘요. 설정에서 켤 수 있어요.', style: t.bodySmall),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => _start(_config),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('이 설정으로 시작'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(s, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
  );
}

class _QuickStartCard extends StatelessWidget {
  const _QuickStartCard({required this.type, required this.voiceLabel, required this.onStart});
  final PracticeType type;
  final String voiceLabel;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;

    Widget item(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 18, color: TalkColors.textSecondary),
          const SizedBox(width: 10),
          Text(label, style: t.bodySmall?.copyWith(fontSize: 13.5)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    return BrandCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(icon: Icons.bolt_rounded, size: 44),
              const Spacer(),
              const Pill(label: '추천', icon: Icons.thumb_up_alt_rounded),
            ],
          ),
          const SizedBox(height: 16),
          Text('빠른 연습', style: t.titleLarge),
          const SizedBox(height: 4),
          Text('분야만 고르면 기본 설정으로 바로 시작해요.', style: t.bodySmall),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: TalkColors.background,
              borderRadius: BorderRadius.circular(TalkRadius.button),
            ),
            child: Column(
              children: [
                item(type.icon, '연습 분야', type.label),
                item(Icons.speed_rounded, '난이도', Difficulty.normal.label),
                item(Icons.format_list_numbered_rounded, '질문 수', '5개'),
                item(Icons.mic_none_rounded, '대화 방식', '음성 + 텍스트'),
                item(Icons.auto_awesome, 'AI 역할', type.aiRole),
                item(Icons.record_voice_over_outlined, '${type.aiRole} 목소리', voiceLabel),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onStart,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('바로 시작'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }
}
