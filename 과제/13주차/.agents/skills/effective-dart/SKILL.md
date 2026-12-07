---
name: effective-dart
description: >-
  Applies the Effective Dart guidelines. Use this skill whenever Dart or Flutter
  code (.dart) is written, modified, refactored, or reviewed.
  Dart/Flutter 코드를 작성, 수정, 리뷰할 때 반드시 사용한다.
---

# Effective Dart

## 1. 발동 알림 (필수)

코드를 작성하기 전에 채팅에 다음 문장을 출력한다.
`(이해도 n%)`로 시작하는 답변 규칙이 있으면 그 바로 뒤에 출력한다.

> ✅ [effective-dart] 스킬이 발동되었습니다.

## 2. 적용 규칙

출처: https://dart.dev/effective-dart (세부 판단이 필요하면 원문을 확인한다)

### Style
- 타입은 `UpperCamelCase`, 파일·디렉터리는 `lowercase_with_underscores`,
  변수·함수·상수는 `lowerCamelCase`로 쓴다.
- import는 `dart:` → `package:` → 상대 경로 순으로 묶고 각 묶음을 정렬한다.
- 흐름 제어문에는 중괄호를 쓰고 `dart format`으로 정리한다.

### Documentation
- 공개 API에는 `///` 문서 주석을 달고, 한 문장 요약으로 시작한다.
- 다른 식별자는 `[대괄호]`로 참조한다.

### Usage
- 컬렉션 리터럴과 문자열 보간을 쓴다.
- 비었는지 검사할 때 `isEmpty`, `isNotEmpty`를 쓴다.
- 변수를 명시적으로 `null`로 초기화하지 않는다.
- 바뀌지 않는 필드는 `final`로, 가능한 생성자는 `const`로 둔다.
- `on` 절이 없는 `catch`를 피한다.

### Design
- bool 이름은 긍정형으로(`isOver`, `canUndo`), 동작 메서드는 동사로 짓는다.
- 외부에 필요 없는 선언은 비공개(`_`)로 둔다.
- 공개 API의 매개변수와 반환 타입을 명시한다.

## 3. 완료 확인

1. `dart format lib test tool`
2. `flutter analyze`에서 문제가 없어야 한다.
3. 채팅에 적용한 주요 규칙을 짧게 보고한다.
