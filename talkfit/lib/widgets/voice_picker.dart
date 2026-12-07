import 'package:flutter/material.dart';

import '../speech/tts_service.dart';
import '../theme.dart';

/// 연습 설정 화면의 AI(면접관) 목소리 선택.
/// - Typecast 사용 시: 추천 성우 카드 목록 (이름·성별·연령·미리 듣기)
/// - 기기 음성만 있을 때: 성별 선택 + 실제 사용될 음성 안내
class VoicePicker extends StatefulWidget {
  const VoicePicker({
    super.key,
    required this.gender,
    required this.voiceId,
    required this.onChanged,
    this.roleLabel = '면접관',
  });

  final VoiceGender gender;
  final String? voiceId;
  final void Function(VoiceGender gender, String? voiceId, String? voiceName) onChanged;
  final String roleLabel;

  @override
  State<VoicePicker> createState() => _VoicePickerState();
}

class _VoicePickerState extends State<VoicePicker> {
  late final Future<List<TtsVoice>> _voices = TtsService.instance.koreanVoices();

  /// 지금 미리 듣기 중인 카드 ('auto' 또는 voice_id)
  String? _playing;
  bool _expanded = false;

  String get _sample =>
      '안녕하세요. 오늘 ${widget.roleLabel == '면접관' ? '면접을 진행하게 된 면접관' : '함께 연습할 ${widget.roleLabel}'}입니다. 먼저 간단하게 자기소개 부탁드립니다.';

  Future<void> _preview(String key, String? voiceId) async {
    final tts = TtsService.instance;
    if (_playing == key) {
      await tts.stop();
      return;
    }
    setState(() => _playing = key);
    await tts.speak(_sample, style: SpeakStyle.interviewer(widget.gender, voiceId: voiceId));
    if (mounted && _playing == key) setState(() => _playing = null);
  }

  @override
  void dispose() {
    if (_playing != null) TtsService.instance.stop();
    super.dispose();
  }

  static String ageLabel(String? age) => switch (age) {
    'young_adult' => '청년',
    'middle_age' => '중년',
    'elder' => '장년',
    _ => '',
  };

  static String genderLabel(VoiceGender? g) => switch (g) {
    VoiceGender.male => '남성',
    VoiceGender.female => '여성',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<VoiceGender>(
          segments: const [
            ButtonSegment(value: VoiceGender.auto, label: Text('전체'), icon: Icon(Icons.people_alt_outlined)),
            ButtonSegment(value: VoiceGender.male, label: Text('남성'), icon: Icon(Icons.man_rounded)),
            ButtonSegment(value: VoiceGender.female, label: Text('여성'), icon: Icon(Icons.woman_rounded)),
          ],
          selected: {widget.gender},
          // 성별을 바꾸면 그 성별의 추천 성우로 자동 선택
          onSelectionChanged: (s) => widget.onChanged(s.first, null, null),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<TtsVoice>>(
          future: _voices,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _InfoBox(icon: Icons.hourglass_top_rounded, text: '사용할 수 있는 목소리를 불러오고 있어요…');
            }
            final voices = snap.data ?? const <TtsVoice>[];
            final recommended =
                voices
                    .where((v) => v.recommended && (widget.gender == VoiceGender.auto || v.gender == widget.gender))
                    .toList()
                  ..sort((a, b) => a.interviewerRank!.compareTo(b.interviewerRank!));
            // Typecast 추천 성우가 없으면(키 없음 등) 기기에 있는 한국어 음성을 보여준다
            final usingDevice = recommended.isEmpty;
            final options = usingDevice
                ? voices
                      .where((v) => widget.gender == VoiceGender.auto || v.gender == null || v.gender == widget.gender)
                      .toList()
                : recommended;
            final auto = pickVoice(voices, widget.gender);
            final selectedId = widget.voiceId != null && options.any((v) => v.id == widget.voiceId)
                ? widget.voiceId
                : null;

            final error = TtsService.instance.lastError;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (usingDevice) ...[
                  const _InfoBox(
                    icon: Icons.info_outline_rounded,
                    text:
                        'Typecast AI 성우가 연결되지 않아 이 기기(브라우저)의 음성을 보여줘요. '
                        'env.json 에 TYPECAST_API_KEY 를 넣고 앱을 다시 실행하면 앵커·기자 성우를 고를 수 있어요.',
                    color: TalkColors.warning,
                  ),
                  const SizedBox(height: 10),
                ],
                if (options.isNotEmpty) _grid(context, options, auto, selectedId) else _deviceVoiceInfo(auto),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  _InfoBox(icon: Icons.error_outline_rounded, text: error, color: TalkColors.warning),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _grid(BuildContext context, List<TtsVoice> voices, TtsVoice? auto, String? selectedId) {
    return LayoutBuilder(
      builder: (context, c) {
        // 카드 안에 이름이 잘리지 않도록 한 줄에 최소 약 200px
        final cols = c.maxWidth >= 640 ? 3 : (c.maxWidth >= 420 ? 2 : 1);
        const gap = 10.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        // 처음에는 일부만 보여주고 "더 보기"로 펼친다 (선택된 성우는 항상 보이게)
        const initialCount = 5;
        final shown = _expanded
            ? voices
            : [
                for (var i = 0; i < voices.length; i++)
                  if (i < initialCount || voices[i].id == selectedId) voices[i],
              ];
        final hidden = voices.length - shown.length;
        final grid = Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: w,
              child: _VoiceCard(
                title: '자동 추천',
                subtitle: auto != null ? auto.displayName : '추천 목소리',
                leading: Icons.auto_awesome,
                selected: selectedId == null,
                playing: _playing == 'auto',
                onTap: () => widget.onChanged(widget.gender, null, null),
                onPlay: () => _preview('auto', null),
              ),
            ),
            for (final v in shown)
              SizedBox(
                width: w,
                child: _VoiceCard(
                  title: v.displayName,
                  subtitle: [genderLabel(v.gender), ageLabel(v.age)].where((s) => s.isNotEmpty).join(' · '),
                  initial: v.displayName.characters.first,
                  selected: selectedId == v.id,
                  playing: _playing == v.id,
                  onTap: () => widget.onChanged(widget.gender, v.id, v.displayName),
                  onPlay: () => _preview(v.id!, v.id),
                ),
              ),
          ],
        );
        if (hidden <= 0 && !_expanded) return grid;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            grid,
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              label: Text(_expanded ? '접기' : '성우 더 보기 ($hidden명)'),
            ),
          ],
        );
      },
    );
  }

  /// 기기 음성만 쓸 수 있을 때
  Widget _deviceVoiceInfo(TtsVoice? v) {
    final tips = <String>[
      if (v != null && widget.gender != VoiceGender.auto && v.gender != widget.gender)
        '이 기기에는 ${widget.gender.label} 한국어 음성이 없어 다른 음성의 높낮이를 조절해 사용해요.',
      if (v != null && !v.isNatural) '더 사람 같은 목소리: Microsoft Edge에서 실행하면 InJoon(남성)·SunHi(여성) Natural 음성을 쓸 수 있어요.',
    ];
    return _VoiceCard(
      title: v?.displayName ?? '기본 음성',
      subtitle: v == null ? '한국어 음성이 없어 기본 음성으로 읽어요' : '이 기기의 음성 (${TtsService.instance.providerLabel})',
      leading: Icons.record_voice_over_rounded,
      selected: true,
      playing: _playing == 'auto',
      onTap: () {},
      onPlay: () => _preview('auto', null),
      footer: tips.isEmpty ? null : tips.map((t) => '· $t').join('\n'),
    );
  }
}

class _VoiceCard extends StatelessWidget {
  const _VoiceCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.playing,
    required this.onTap,
    required this.onPlay,
    this.initial,
    this.leading,
    this.footer,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final String? initial;
  final IconData? leading;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(TalkRadius.button);
    return Semantics(
      selected: selected,
      button: true,
      label: '$title $subtitle',
      child: Material(
        color: selected ? TalkColors.primarySoft : TalkColors.card,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: selected ? TalkColors.primary : TalkColors.border, width: selected ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: selected ? TalkColors.gradient : null,
                        color: selected ? null : TalkColors.background,
                      ),
                      child: initial != null
                          ? Text(
                              initial!,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: selected ? Colors.white : TalkColors.text,
                              ),
                            )
                          : Icon(leading, size: 20, color: selected ? Colors.white : TalkColors.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                ),
                              ),
                              if (selected) ...[
                                const SizedBox(width: 4),
                                const Icon(Icons.check_circle_rounded, size: 16, color: TalkColors.primary),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: TalkColors.textSecondary, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: playing ? '정지' : '미리 듣기',
                      onPressed: onPlay,
                      style: IconButton.styleFrom(
                        backgroundColor: playing ? TalkColors.accent : TalkColors.accentSoft,
                        foregroundColor: playing ? Colors.white : TalkColors.accent,
                      ),
                      icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20),
                    ),
                  ],
                ),
                if (footer != null) ...[
                  const SizedBox(height: 8),
                  Text(footer!, style: const TextStyle(fontSize: 12, color: TalkColors.textSecondary, height: 1.4)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.icon, required this.text, this.color = TalkColors.accent});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(TalkRadius.button),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4))),
        ],
      ),
    );
  }
}
