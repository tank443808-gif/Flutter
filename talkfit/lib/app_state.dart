import 'package:flutter/material.dart';

import 'mock_ai.dart';
import 'models.dart';
import 'speech/tts_service.dart';

/// 앱 전역 상태: 로그인, 연습 기록, 사용자 설정, 현재 탭
class AppState extends ChangeNotifier {
  // ── 계정 ──
  String? _nickname;
  String? _email;
  String? _provider;

  String? get nickname => _nickname;
  String? get email => _email;
  String? get provider => _provider;
  bool get isLoggedIn => _nickname != null;

  void login({required String provider, String? email}) {
    _provider = provider;
    _email = email ?? '$provider 계정';
    _nickname = email != null ? email.split('@').first : '$provider 사용자';
    if (_records.isEmpty) _records.addAll(MockAi.demoRecords());
    notifyListeners();
  }

  void logout() {
    _nickname = null;
    _email = null;
    _provider = null;
    _records.clear(); // 기록은 계정에 귀속 → 로그아웃 시 화면에서 제거
    notifyListeners();
  }

  // ── 연습 기록 ──
  final List<PracticeRecord> _records = [];

  /// 최신순
  List<PracticeRecord> get records =>
      List.unmodifiable([..._records]..sort((a, b) => b.startedAt.compareTo(a.startedAt)));

  bool isSaved(String id) => _records.any((r) => r.id == id);

  void saveRecord(PracticeRecord r) {
    if (!isLoggedIn || isSaved(r.id)) return;
    _records.add(r);
    notifyListeners();
  }

  void deleteRecord(String id) {
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  void clearRecords() {
    _records.clear();
    notifyListeners();
  }

  // ── 사용자 설정 ──
  VoiceInputMode _voiceInputMode = VoiceInputMode.manual;
  bool _voiceStorageConsent = false;
  bool _notifications = true;

  VoiceInputMode get voiceInputMode => _voiceInputMode;
  bool get voiceStorageConsent => _voiceStorageConsent;
  bool get notifications => _notifications;

  set voiceInputMode(VoiceInputMode v) {
    _voiceInputMode = v;
    notifyListeners();
  }

  set voiceStorageConsent(bool v) {
    _voiceStorageConsent = v;
    notifyListeners();
  }

  set notifications(bool v) {
    _notifications = v;
    notifyListeners();
  }

  /// 면접관(AI) 목소리 성별
  VoiceGender _aiVoiceGender = VoiceGender.auto;
  VoiceGender get aiVoiceGender => _aiVoiceGender;
  set aiVoiceGender(VoiceGender v) {
    _aiVoiceGender = v;
    _aiVoiceId = null; // 성별을 바꾸면 그 성별의 추천 목소리로 다시 자동 선택
    notifyListeners();
  }

  /// 직접 고른 면접관 성우 (Typecast voice_id, null = 자동)
  String? _aiVoiceId;
  String? get aiVoiceId => _aiVoiceId;
  set aiVoiceId(String? v) {
    _aiVoiceId = v;
    notifyListeners();
  }

  /// 마지막으로 고른 목소리 이름 (다음 연습의 기본값)
  String? _aiVoiceName;

  /// 연습 설정에서 고른 목소리를 다음 연습의 기본값으로 기억
  void rememberVoice(PracticeConfig c) {
    _aiVoiceGender = c.voiceGender;
    _aiVoiceId = c.voiceId;
    _aiVoiceName = c.voiceName;
    notifyListeners();
  }

  /// 기본 설정(빠른 연습 등)에 마지막 목소리 적용
  PracticeConfig defaultConfig(PracticeType type) =>
      PracticeConfig(type: type).withVoice(_aiVoiceGender, id: _aiVoiceId, name: _aiVoiceName);

  /// 연습 설정에 맞는 말투 (면접은 차분한 면접관 말투)
  static SpeakStyle voiceStyleFor(PracticeConfig c) => c.type == PracticeType.interview
      ? SpeakStyle.interviewer(c.voiceGender, voiceId: c.voiceId)
      : SpeakStyle.casual(c.voiceGender, voiceId: c.voiceId);

  /// AI 질문을 음성으로 읽어 줄지
  bool _aiVoice = true;
  bool get aiVoice => _aiVoice;
  set aiVoice(bool v) {
    _aiVoice = v;
    notifyListeners();
  }

  // ── 하단 메뉴 탭 ──
  int _tab = 0;
  int get tab => _tab;
  set tab(int v) {
    _tab = v;
    notifyListeners();
  }
}

/// 위젯 트리에 AppState 를 제공하고, 변경 시 의존 위젯을 다시 그린다.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// 빌드에 의존하지 않고 값만 읽을 때 (콜백 내부 등)
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
