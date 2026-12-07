import 'dart:convert';
import 'dart:io';

/// Runs one step of the file-backed unit test workflow.
Future<void> main(List<String> args) async {
  try {
    await _run(args);
  } on WorkflowException catch (error) {
    stderr.writeln('오류: ${error.message}');
    exitCode = 1;
  } on FormatException catch (error) {
    stderr.writeln('오류: 상태 파일이 올바르지 않습니다. ${error.message}');
    exitCode = 1;
  }
}

Future<void> _run(List<String> args) async {
  if (args.length < 2) {
    throw const WorkflowException(
      '사용법: workflow.dart '
      '<start|implement|test|verify|status> <기능> [소스 테스트]',
    );
  }
  final command = args[0];
  final workflow = Workflow(args[1]);
  switch (command) {
    case 'start':
      if (args.length != 4) {
        throw const WorkflowException('start에는 소스와 테스트 경로가 필요합니다.');
      }
      workflow.start(args[2], args[3]);
    case 'implement':
      workflow.implement();
    case 'test':
      await workflow.test(_runFlutterTest);
    case 'verify':
      workflow.verify();
    case 'status':
      stdout.writeln(workflow.describe());
      return;
    default:
      throw WorkflowException('알 수 없는 명령: $command');
  }
  stdout.writeln(workflow.describe());
}

Future<bool> _runFlutterTest(String path) async {
  final process = await Process.start(
    'flutter',
    ['test', path],
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );
  return await process.exitCode == 0;
}

/// An invalid workflow operation.
class WorkflowException implements Exception {
  /// Creates an exception explained by [message].
  const WorkflowException(this.message);

  /// The reason the operation was rejected.
  final String message;
}

/// A workflow whose state lives in a file rather than in memory.
class Workflow {
  /// Creates a workflow for [feature] that stores its state in [directory].
  Workflow(this.feature, {this.directory = '.workflow'}) {
    if (!RegExp(r'^[a-z0-9_]+$').hasMatch(feature)) {
      throw const WorkflowException('기능 이름은 영문 소문자, 숫자, _만 쓸 수 있습니다.');
    }
  }

  /// The name of the feature.
  final String feature;

  /// The directory that holds the state file.
  final String directory;

  File get _file => File('$directory/$feature.json');

  /// Begins a new cycle for the [source] and [test] files.
  void start(String source, String test) {
    final exists = _file.existsSync();
    final data = exists
        ? _load(const ['verified'])
        : <String, dynamic>{'feature': feature, 'history': <dynamic>[]};
    data['source'] = source;
    data['test'] = test;
    data.remove('hashes');
    _move(data, 'planned');
  }

  /// Records that the source and test files are written.
  void implement() {
    final data = _load(const ['planned', 'implemented', 'failed', 'tested']);
    data['hashes'] = _hashes(data);
    _move(data, 'implemented');
  }

  /// Runs the tests with [runner] and records the result.
  Future<void> test(Future<bool> Function(String path) runner) async {
    final data = _load(const ['implemented']);
    _checkHashes(data);
    final hasPassed = await runner(data['test'] as String);
    _checkHashes(data);
    _move(data, hasPassed ? 'tested' : 'failed');
    if (!hasPassed) {
      throw const WorkflowException('테스트 실패: 수정 후 implement부터 다시 하세요.');
    }
  }

  /// Confirms that the files have not changed since the tests passed.
  void verify() {
    final data = _load(const ['tested']);
    _checkHashes(data);
    _move(data, 'verified');
  }

  /// Describes the saved state and history.
  String describe() {
    if (!_file.existsSync()) {
      return '$feature: 시작 전';
    }
    final data = _read();
    final lines = ['$feature: ${data['state']}'];
    for (final entry in data['history'] as List<dynamic>) {
      lines.add('  ${entry['at']} ${entry['from']} -> ${entry['to']}');
    }
    return lines.join('\n');
  }

  Map<String, dynamic> _load(List<String> allowed) {
    if (!_file.existsSync()) {
      throw const WorkflowException('상태 파일이 없습니다. start부터 실행하세요.');
    }
    final data = _read();
    if (!allowed.contains(data['state'])) {
      throw WorkflowException(
        '현재 상태는 ${data['state']}입니다. 필요한 상태: ${allowed.join(', ')}',
      );
    }
    return data;
  }

  Map<String, dynamic> _read() {
    final data = jsonDecode(_file.readAsStringSync());
    if (data is! Map<String, dynamic> ||
        data['history'] is! List<dynamic> ||
        data['source'] is! String ||
        data['test'] is! String) {
      throw const WorkflowException('상태 파일의 형식이 올바르지 않습니다.');
    }
    const transitions = {
      'none': ['planned'],
      'planned': ['implemented'],
      'implemented': ['implemented', 'tested', 'failed'],
      'failed': ['implemented'],
      'tested': ['implemented', 'verified'],
      'verified': ['planned'],
    };
    var previous = 'none';
    for (final entry in data['history'] as List<dynamic>) {
      if (entry is! Map<String, dynamic> ||
          entry['from'] != previous ||
          !(transitions[previous]?.contains(entry['to']) ?? false)) {
        throw const WorkflowException('상태 이력이 이어지지 않습니다.');
      }
      previous = entry['to'] as String;
    }
    if (data['state'] != previous) {
      throw const WorkflowException('현재 상태가 이력과 다릅니다.');
    }
    return data;
  }

  void _move(Map<String, dynamic> data, String next) {
    (data['history'] as List<dynamic>).add({
      'from': data['state'] ?? 'none',
      'to': next,
      'at': DateTime.now().toIso8601String(),
    });
    data['state'] = next;
    Directory(directory).createSync(recursive: true);
    final temporary = File('${_file.path}.tmp');
    const encoder = JsonEncoder.withIndent('  ');
    temporary.writeAsStringSync('${encoder.convert(data)}\n', flush: true);
    temporary.renameSync(_file.path);
  }

  void _checkHashes(Map<String, dynamic> data) {
    if (jsonEncode(data['hashes']) != jsonEncode(_hashes(data))) {
      throw const WorkflowException('기록 이후 파일이 바뀌었습니다. implement부터 다시 하세요.');
    }
  }

  Map<String, String> _hashes(Map<String, dynamic> data) => {
    for (final key in const ['source', 'test']) key: _hash(data[key] as String),
  };

  String _hash(String path) {
    final file = File(path);
    if (!file.existsSync()) {
      throw WorkflowException('파일이 없습니다: $path');
    }
    // FNV-1a detects accidental edits without an extra dependency.
    var hash = 0x811c9dc5;
    for (final byte in file.readAsBytesSync()) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
