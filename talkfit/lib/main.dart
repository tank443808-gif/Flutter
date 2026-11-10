import 'package:flutter/material.dart';

import 'app_state.dart';
import 'screens/shell.dart';
import 'theme.dart';

void main() {
  runApp(TalkFitApp(state: AppState()));
}

class TalkFitApp extends StatelessWidget {
  const TalkFitApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'TalkFit',
        debugShowCheckedModeBanner: false,
        theme: buildTalkTheme(),
        themeMode: ThemeMode.light, // 가이드: 밝은 배경 유지
        home: const AppShell(),
      ),
    );
  }
}
