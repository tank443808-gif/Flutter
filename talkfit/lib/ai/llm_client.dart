/// AI 모델(Claude, Gemini 등)에 "JSON 형식 응답"을 요청하는 공통 인터페이스.
/// 질문 생성·답변 평가·성장 분석 로직([ClaudeCoach])은 이 인터페이스만 사용하므로
/// 어떤 AI 서비스로든 바꿔 끼울 수 있다.
abstract class JsonLlmClient {
  /// 화면 표시용 이름 (예: "Gemini 3.6 Flash")
  String get label;

  /// [schema](JSON Schema)에 맞는 JSON 응답을 받아 Map 으로 돌려준다.
  /// [effort]: 'low' | 'medium' | 'high' — 생각하는 깊이 (빠르게/정확하게)
  /// 실패하면 사용자에게 보여줄 메시지를 담은 AiException 을 던진다.
  Future<Map<String, dynamic>> createJson({
    required String system,
    required String user,
    required Map<String, dynamic> schema,
    String effort = 'low',
    int maxTokens = 16000,
    Duration timeout = const Duration(seconds: 120),
  });
}
