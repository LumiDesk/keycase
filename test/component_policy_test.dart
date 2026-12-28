import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<File> dartFiles(Directory root) {
  return root
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList(growable: false);
}

void main() {
  test('禁止重新引入底部单选弹层与分段单选控件', () {
    final files = dartFiles(Directory('lib'));
    final hits = <String>[];

    for (final file in files) {
      final source = file.readAsStringSync();
      final path = file.path.replaceAll('\\', '/');
      if (source.contains('showKcOptionSheet') ||
          source.contains('KcSegmentedControl')) {
        hits.add(path);
        continue;
      }
      if (source.contains('showModalBottomSheet') &&
          path != 'lib/pages/sheets.dart') {
        hits.add(path);
      }
    }

    expect(hits, isEmpty, reason: '单选必须走 KcMenuRow / 锚点菜单');
  });

  test('Material Dialog 全部由 LumiDesk SolidDialog 承担', () {
    final files = dartFiles(Directory('lib'));
    final hits = <String>[];
    final materialDialog = RegExp(
      r'\b(AlertDialog|SimpleDialog|showDialog|showAdaptiveDialog)\b',
    );

    for (final file in files) {
      final source = file.readAsStringSync();
      if (materialDialog.hasMatch(source)) {
        hits.add(file.path.replaceAll('\\', '/'));
      }
    }

    expect(hits, isEmpty, reason: '必须使用 solid_dialog 的 SolidDialog 与统一封装');
  });

  test('触感统一经 KcHaptics 分派，不能绕过偏好开关', () {
    final files = dartFiles(Directory('lib'));
    final hits = <String>[];

    for (final file in files) {
      final source = file.readAsStringSync();
      final path = file.path.replaceAll('\\', '/');
      if (path == 'lib/app/haptics.dart') continue;
      if (source.contains('HapticFeedback')) hits.add(path);
    }

    expect(hits, isEmpty, reason: '直接调用 HapticFeedback 会绕过触感开关');
  });
}
