/// 답변이 평가할 수 있는 실제 내용인지 미리 검사한다.
/// (같은 글자 반복, 자음·모음만 입력, 기호만 입력 등은 점수를 줄 수 없다)
class AnswerCheck {
  AnswerCheck._();

  static final _spaceOrPunct = RegExp(r'[\s.,!?~…·\-_=+*/\\|"`()\[\]{}<>:;]+');
  static final _syllable = RegExp(r'[가-힣]');
  static final _jamo = RegExp(r'[ㄱ-ㅎㅏ-ㅣ]');
  static final _latinOrDigit = RegExp(r'[A-Za-z0-9]');
  static final _repeatedUnit = RegExp(r'^(.{1,5})\1{3,}$');

  /// 의미 없는 답변이면 그 이유를, 평가할 수 있으면 null 을 돌려준다.
  static String? problem(String? answer) {
    final compact = (answer ?? '').replaceAll(_spaceOrPunct, '');
    if (compact.isEmpty) return '답변 내용이 없습니다.';

    final jamo = _jamo.allMatches(compact).length;
    if (jamo / compact.length > 0.5) {
      return '자음·모음만 입력되어 의미를 알 수 없는 답변입니다.';
    }
    if ((compact.length >= 4 && compact.runes.toSet().length <= 2) || _repeatedUnit.hasMatch(compact)) {
      return '같은 글자를 반복한 답변이라 의미를 알 수 없습니다.';
    }
    final syllables = _syllable.allMatches(compact).length;
    final latin = _latinOrDigit.allMatches(compact).length;
    if (syllables < 4 && latin < 6) {
      return '평가할 수 있는 내용이 거의 없는 답변입니다.';
    }
    return null;
  }

  static bool isMeaningful(String? answer) => problem(answer) == null;
}
