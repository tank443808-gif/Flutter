import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/workflow.dart';

void main() {
  late Directory directory;
  late File source;
  late File testFile;

  // Every call makes a new object, so state can only come from the file.
  Workflow open() => Workflow('sample', directory: '${directory.path}/state');
  Future<bool> pass(String path) async => true;
  Future<bool> fail(String path) async => false;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('workflow_test');
    source = File('${directory.path}/a.dart')..writeAsStringSync('a');
    testFile = File('${directory.path}/a_test.dart')..writeAsStringSync('t');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  void begin() {
    open().start(source.path, testFile.path);
    open().implement();
  }

  test('resumes each step from the file', () async {
    begin();
    await open().test(pass);
    open().verify();
    expect(open().describe(), startsWith('sample: verified'));
  });

  test('rejects skipped steps', () {
    begin();
    expect(() => open().verify(), throwsA(isA<WorkflowException>()));
  });

  test('records a failure and allows a retry', () async {
    begin();
    await expectLater(open().test(fail), throwsA(isA<WorkflowException>()));
    expect(open().describe(), startsWith('sample: failed'));
    open().implement();
    await open().test(pass);
  });

  test('rejects edits made after testing', () async {
    begin();
    await open().test(pass);
    source.writeAsStringSync('changed');
    expect(() => open().verify(), throwsA(isA<WorkflowException>()));
  });

  test('rejects a tampered state', () {
    begin();
    final file = File('${directory.path}/state/sample.json');
    file.writeAsStringSync(
      file.readAsStringSync().replaceFirst(
        '"state": "implemented"',
        '"state": "tested"',
      ),
    );
    expect(() => open().verify(), throwsA(isA<WorkflowException>()));
  });
}
