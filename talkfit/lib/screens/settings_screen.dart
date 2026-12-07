import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import 'login_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: PageBody(
        maxWidth: 760,
        children: [
          // ── 계정 ──
          SectionCard(
            title: '계정',
            icon: Icons.person_outline_rounded,
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: app.isLoggedIn ? TalkColors.gradient : null,
                    color: app.isLoggedIn ? null : TalkColors.background,
                    shape: BoxShape.circle,
                  ),
                  child: app.isLoggedIn
                      ? Text(
                          app.nickname!.characters.first.toUpperCase(),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                        )
                      : const Icon(Icons.person_outline_rounded, color: TalkColors.textSecondary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.isLoggedIn ? app.nickname! : '비회원으로 이용 중', style: t.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        app.isLoggedIn ? '${app.email} · ${app.provider} 로그인' : '로그인하면 기록 저장과 성장 분석을 이용할 수 있어요.',
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                app.isLoggedIn
                    ? OutlinedButton(onPressed: app.logout, child: const Text('로그아웃'))
                    : FilledButton(
                        onPressed: () =>
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
                        child: const Text('로그인'),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 음성 입력 ──
          SectionCard(
            title: '음성',
            icon: Icons.mic_none_rounded,
            child: Column(
              children: [
                for (final m in VoiceInputMode.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _OptionTile(
                      title: m.label,
                      subtitle: m.description,
                      selected: app.voiceInputMode == m,
                      onTap: () => app.voiceInputMode = m,
                    ),
                  ),
                const Divider(height: 28),
                _SwitchRow(
                  title: 'AI 음성 응답',
                  subtitle: 'AI의 질문을 음성으로 읽어 줍니다. 끄면 텍스트로만 표시됩니다.',
                  value: app.aiVoice,
                  onChanged: (v) => app.aiVoice = v,
                ),
                if (app.aiVoice) ...[
                  const SizedBox(height: 10),
                  Text('면접관 목소리는 각 연습의 [연습 설정] 화면에서 고를 수 있어요.', style: t.bodySmall),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 개인정보 / 알림 ──
          SectionCard(
            title: '개인정보 및 알림',
            icon: Icons.shield_outlined,
            child: Column(
              children: [
                _SwitchRow(
                  title: '음성 원본 저장 동의',
                  subtitle:
                      '동의 시 연습 중 녹음된 음성을 기록과 함께 보관합니다. '
                      '동의하지 않으면 음성은 텍스트 변환 후 저장되지 않습니다.',
                  value: app.voiceStorageConsent,
                  onChanged: (v) => app.voiceStorageConsent = v,
                ),
                const Divider(height: 28),
                _SwitchRow(
                  title: '연습 알림',
                  subtitle: '꾸준한 연습을 위한 알림을 받습니다.',
                  value: app.notifications,
                  onChanged: (v) => app.notifications = v,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const Center(child: HomeLogoButton(logo: TalkLogo(size: 26, showSlogan: true))),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.title, required this.subtitle, required this.selected, required this.onTap});
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? TalkColors.primarySoft : TalkColors.background,
      borderRadius: BorderRadius.circular(TalkRadius.button),
      child: InkWell(
        borderRadius: BorderRadius.circular(TalkRadius.button),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TalkRadius.button),
            border: Border.all(color: selected ? TalkColors.primary : Colors.transparent, width: 1.5),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: selected ? TalkColors.primary : TalkColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.subtitle, required this.value, required this.onChanged});
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
