import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:talkfit/speech/tts_service.dart';
import 'package:talkfit/speech/typecast_tts_service.dart';

import 'fake_tts.dart';

final _voicesJson = jsonEncode([
  {
    'voice_id': 'tc_child',
    'voice_name': {'eng': 'Kid', 'kor': '아이'},
    'gender': 'male',
    'age': 'child',
    'models': [
      {
        'version': 'ssfm-v31',
        'emotions': ['normal'],
      },
    ],
    'use_cases': [],
    'voice_type': 'original',
    'preview_url': null,
  },
  {
    'voice_id': 'tc_male_mid',
    'voice_name': {'eng': 'Daejin', 'kor': '대진'},
    'gender': 'male',
    'age': 'middle_age',
    'models': [
      {
        'version': 'ssfm-v31',
        'emotions': ['normal'],
      },
    ],
    'use_cases': [],
    'voice_type': 'original',
    'preview_url': null,
  },
  {
    'voice_id': 'tc_female_young',
    'voice_name': {'eng': 'Sena', 'kor': '세나'},
    'gender': 'female',
    'age': 'young_adult',
    'models': [
      {
        'version': 'ssfm-v31',
        'emotions': ['normal'],
      },
    ],
    'use_cases': [],
    'voice_type': 'original',
    'preview_url': null,
  },
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('음성 목록을 받아 면접관에 어울리는 목소리를 고른다', () async {
    late http.Request voicesReq;
    final tts = TypecastTtsService(
      apiKey: 'tc-key',
      fallback: FakeTts(),
      httpClient: MockClient((req) async {
        voicesReq = req;
        return http.Response.bytes(utf8.encode(_voicesJson), 200);
      }),
    );

    final voices = await tts.koreanVoices();
    expect(voicesReq.url.toString(), 'https://api.typecast.ai/v3/voices?model=ssfm-v31');
    expect(voicesReq.headers['X-API-KEY'], 'tc-key');
    expect(voicesReq.headers['User-Agent'], contains('source=api-page; generated_by=claude-code'));
    expect(voices.map((v) => v.name), ['아이', '대진', '세나']);

    expect(pickVoice(voices, VoiceGender.male)!.id, 'tc_male_mid'); // 어린 목소리 제외
    expect(pickVoice(voices, VoiceGender.female)!.id, 'tc_female_young');
  });

  test('인증 오류(401)면 기기 음성으로 대신 읽고, 이후에는 Typecast 를 쓰지 않는다', () async {
    var calls = 0;
    final fallback = FakeTts(duration: const Duration(milliseconds: 10));
    final tts = TypecastTtsService(
      apiKey: 'bad',
      fallback: fallback,
      httpClient: MockClient((req) async {
        calls++;
        return http.Response('{"detail":"unauthorized"}', 401);
      }),
    );

    expect(await tts.speak('안녕하세요.'), isTrue);
    expect(fallback.spoken, ['안녕하세요.']);
    expect(tts.lastError, contains('API 키'));
    expect(tts.providerLabel, contains('사용 불가'));

    final before = calls;
    await tts.speak('두 번째 질문입니다.');
    expect(calls, before); // 더 이상 요청하지 않음
    expect(fallback.spoken.last, '두 번째 질문입니다.');
  });

  test('음성 생성 요청에 설정한 목소리·모델·한국어·속도가 들어간다', () async {
    Map<String, dynamic>? ttsBody;
    final tts = TypecastTtsService(
      apiKey: 'k',
      fallback: FakeTts(),
      httpClient: MockClient((req) async {
        if (req.url.path == '/v3/voices') return http.Response.bytes(utf8.encode(_voicesJson), 200);
        ttsBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response('', 402); // 크레딧 부족 → 재생 없이 기기 음성으로 대체
      }),
    );

    await tts.speak('자기소개 부탁드립니다.', style: SpeakStyle.interviewer(VoiceGender.male));
    expect(ttsBody!['voice_id'], 'tc_male_mid');
    expect(ttsBody!['model'], 'ssfm-v31');
    expect(ttsBody!['language'], 'kor');
    expect((ttsBody!['output'] as Map)['audio_tempo'], closeTo(0.92, 0.001));
    expect((ttsBody!['output'] as Map)['audio_format'], 'mp3');
    expect(tts.lastError, contains('크레딧'));
  });

  test('키가 없으면 기기 음성을 쓴다', () {
    expect(TtsService.create(), isNot(isA<TypecastTtsService>()));
    expect(Uint8List(0), isEmpty);
  });
}
