---
name: unit-test-workflow
description: >-
  Runs a file-backed unit test workflow. Use this skill when the user asks to
  implement or change a unit of functionality.
  단위 기능 구현이나 변경을 요청받았을 때 사용한다.
---

# 단위 테스트 워크플로우

상태는 대화 기억이 아니라 `.workflow/<기능>.json` 파일에 저장한다.
각 단계는 저장된 이전 상태를 읽어 검사한다. 순서가 틀리면 거부된다.

```text
planned → implemented → tested → verified
               ↑           │
               └─ failed ←─┘ (테스트 실패 시 수정 후 implement부터)
```

## 순서

프로젝트 루트에서 실행한다. 기능 이름은 영문 소문자, 숫자, `_`로 짓는다.

1. 상태 확인: `dart run tool/workflow.dart status <기능>`
   - 이미 진행 중이면 저장된 상태의 다음 단계부터 이어서 한다.
2. 계획: `dart run tool/workflow.dart start <기능> <소스 파일> <테스트 파일>`
3. 소스와 단위 테스트를 작성한다. (`effective-dart` 스킬 적용)
4. 구현 기록: `dart run tool/workflow.dart implement <기능>`
5. 테스트: `dart run tool/workflow.dart test <기능>`
   - 실패하면 코드를 고치고 4번부터 다시 한다.
6. 검증: `dart run tool/workflow.dart verify <기능>`
   - 저장된 이력이 이어지는지, 테스트 이후 파일이 바뀌지 않았는지 검사한다.

`verified`가 되기 전에는 완료라고 보고하지 않는다.
상태 파일을 직접 편집하지 않는다. 마지막에 `status` 출력을 보고한다.
