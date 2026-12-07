import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/speech/tts_service.dart';

// 실제 브라우저/OS 에서 보이는 한국어 음성 이름들
const _edge = [
  TtsVoice(name: 'Microsoft Heami - Korean (Korean)', locale: 'ko-KR'),
  TtsVoice(name: 'Microsoft InJoon Online (Natural) - Korean (Korea)', locale: 'ko-KR'),
  TtsVoice(name: 'Microsoft SunHi Online (Natural) - Korean (Korea)', locale: 'ko-KR'),
  TtsVoice(name: 'Microsoft Aria Online (Natural) - English (United States)', locale: 'en-US'),
];
const _chrome = [
  TtsVoice(name: 'Microsoft Heami - Korean (Korean)', locale: 'ko-KR'),
  TtsVoice(name: 'Google 한국의', locale: 'ko-KR'),
  TtsVoice(name: 'Google US English', locale: 'en-US'),
];

void main() {
  group('목소리 선택', () {
    test('Edge: 원하는 성별의 Natural 음성을 고른다', () {
      expect(pickVoice(_edge, VoiceGender.male)!.name, contains('InJoon'));
      expect(pickVoice(_edge, VoiceGender.female)!.name, contains('SunHi'));
      expect(pickVoice(_edge, VoiceGender.auto)!.isNatural, isTrue);
    });

    test('Chrome: 기계음(Heami)보다 Google 음성을 우선한다', () {
      expect(pickVoice(_chrome, VoiceGender.auto)!.name, 'Google 한국의');
    });

    test('남성 음성이 없으면 가장 자연스러운 음성으로 대체한다', () {
      final v = pickVoice(_chrome, VoiceGender.male)!;
      expect(v.name, 'Google 한국의');
      expect(v.gender, isNot(VoiceGender.male)); // → 높낮이 보정 대상
    });

    test('Android 음성 이름으로도 성별을 구분한다', () {
      expect(TtsVoice.classifyGender('ko-kr-x-kod-network'), VoiceGender.male);
      expect(TtsVoice.classifyGender('ko-kr-x-ism-local'), VoiceGender.female);
      expect(const TtsVoice(name: 'ko-kr-x-kod-network', locale: 'ko-KR').isNatural, isTrue);
    });

    test('추천 면접관 성우를 우선하고, 직접 고른 목소리가 있으면 그것을 쓴다', () {
      const voices = [
        TtsVoice(
          id: 'tc_foreign',
          name: '브랜든',
          locale: 'ko-KR',
          provider: 'typecast',
          knownGender: VoiceGender.male,
          age: 'middle_age',
        ),
        TtsVoice(
          id: 'tc_anchor2',
          name: '대길',
          locale: 'ko-KR',
          provider: 'typecast',
          knownGender: VoiceGender.male,
          age: 'young_adult',
          interviewerRank: 4,
        ),
        TtsVoice(
          id: 'tc_anchor1',
          name: '송진섭 앵커',
          locale: 'ko-KR',
          provider: 'typecast',
          knownGender: VoiceGender.male,
          age: 'middle_age',
          interviewerRank: 0,
        ),
      ];
      expect(pickVoice(voices, VoiceGender.male)!.id, 'tc_anchor1');
      expect(pickVoice(voices, VoiceGender.male, preferId: 'tc_anchor2')!.id, 'tc_anchor2');
      expect(pickVoice(voices, VoiceGender.male, preferId: 'missing')!.id, 'tc_anchor1');
    });

    test('한국어 음성이 없으면 null', () {
      expect(pickVoice(const [TtsVoice(name: 'Google US English', locale: 'en-US')], VoiceGender.auto), isNull);
    });
  });

  test('문장 단위로 나눠 문장 사이에 쉼을 둔다', () {
    expect(splitSentences('안녕하세요. 지원 동기를 말씀해 주세요? 좋습니다!'), ['안녕하세요.', '지원 동기를 말씀해 주세요?', '좋습니다!']);
    expect(splitSentences('마침표 없는 질문'), ['마침표 없는 질문']);
  });

  test('면접관 말투는 보통보다 조금 차분하다', () {
    final s = SpeakStyle.interviewer(VoiceGender.male);
    expect(s.rate, lessThan(1.0));
    expect(s.sentencePause, isNotNull);
  });
}
