import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/logo.dart';
import 'growth_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

/// PC: 좌측 사이드 메뉴 / 모바일: 하단 메뉴
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const destinations = [
    (Icons.dashboard_outlined, Icons.dashboard_rounded, '홈'),
    (Icons.history_rounded, Icons.history_rounded, '연습 기록'),
    (Icons.insights_outlined, Icons.insights_rounded, 'AI 성장 분석'),
    (Icons.settings_outlined, Icons.settings_rounded, '설정'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 840;

    final body = IndexedStack(
      index: app.tab,
      children: const [HomeScreen(), HistoryScreen(), GrowthScreen(), SettingsScreen()],
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _SideMenu(selected: app.tab, onSelect: (i) => app.tab = i),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: TalkColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: app.tab,
          onDestinationSelected: (i) => app.tab = i,
          destinations: [
            for (final d in destinations)
              NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
          ],
        ),
      ),
    );
  }
}

class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      decoration: const BoxDecoration(
        color: TalkColors.card,
        border: Border(right: BorderSide(color: TalkColors.border)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Align(
                alignment: Alignment.centerLeft,
                child: HomeLogoButton(logo: TalkLogo(size: 30)),
              ),
            ),
            for (var i = 0; i < AppShell.destinations.length; i++)
              _MenuItem(
                icon: selected == i ? AppShell.destinations[i].$2 : AppShell.destinations[i].$1,
                label: AppShell.destinations[i].$3,
                selected: selected == i,
                onTap: () => onSelect(i),
              ),
            const Spacer(),
            if (MediaQuery.sizeOf(context).height >= 600)
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: TalkColors.gradient,
                  borderRadius: BorderRadius.circular(TalkRadius.card),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.auto_awesome, color: Colors.white, size: 20),
                    SizedBox(height: 8),
                    Text(
                      TalkLogo.slogan,
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.4),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '매일 10분, AI 코치와 함께 연습해 보세요.',
                      style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 12, height: 1.4),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? TalkColors.primary : TalkColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected ? TalkColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(TalkRadius.button),
        child: InkWell(
          borderRadius: BorderRadius.circular(TalkRadius.button),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? TalkColors.primary : TalkColors.text,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
