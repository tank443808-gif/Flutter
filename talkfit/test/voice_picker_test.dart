import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/speech/tts_service.dart';
import 'package:talkfit/theme.dart';
import 'package:talkfit/widgets/voice_picker.dart';

import 'fake_tts.dart';

const _voices = [
  TtsVoice(
    id: 'tc_a',
    name: '송진섭 앵커',
    locale: 'ko-KR',
    provider: 'typecast',
    knownGender: VoiceGender.male,
    age: 'middle_age',
    interviewerRank: 0,
  ),
  TtsVoice(
    id: 'tc_b',
    name: '김경화 앵커',
    locale: 'ko-KR',
    provider: 'typecast',
    knownGender: VoiceGender.female,
    age: 'middle_age',
    interviewerRank: 1,
  ),
  TtsVoice(id: 'tc_x', name: '브랜든', locale: 'ko-KR', provider: 'typecast', knownGender: VoiceGender.male),
];

void main() {
  for (final width in [340.0, 900.0]) {
    testWidgets('성우 카드 표시·선택·미리 듣기 (${width.toInt()}px)', (tester) async {
      final tts = FakeTts(voices: _voices, duration: const Duration(milliseconds: 50));
      TtsService.instance = tts;
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      var gender = VoiceGender.auto;
      String? id;
      String? name;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTalkTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: VoicePicker(
                  gender: gender,
                  voiceId: id,
                  onChanged: (g, i, n) => setState(() {
                    gender = g;
                    id = i;
                    name = n;
                  }),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 추천 성우만 표시 (외국 성우 제외) + 자동 추천 카드
      expect(find.text('자동 추천'), findsOneWidget);
      expect(find.text('송진섭 앵커'), findsWidgets);
      expect(find.text('김경화 앵커'), findsOneWidget);
      expect(find.text('브랜든'), findsNothing);
      expect(find.text('여성 · 중년'), findsOneWidget);

      // 카드를 누르면 그 성우로 선택
      await tester.tap(find.text('김경화 앵커'));
      await tester.pumpAndSettle();
      expect(id, 'tc_b');
      expect(name, '김경화 앵커');

      // 성별 필터 → 남성만 보이고 자동 선택으로 돌아감
      await tester.tap(find.text('남성'));
      await tester.pumpAndSettle();
      expect(gender, VoiceGender.male);
      expect(id, isNull);
      expect(find.text('김경화 앵커'), findsNothing);

      // 미리 듣기
      await tester.tap(find.byTooltip('미리 듣기').last);
      await tester.pump();
      expect(tts.spoken, hasLength(1));
      expect(tts.styles.single.voiceId, 'tc_a');
      await tester.pump(const Duration(milliseconds: 100));
    });
  }
}
