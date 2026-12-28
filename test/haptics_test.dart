import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keycase/app/haptics.dart';
import 'package:keycase/pages/app_shell.dart';
import 'package:keycase/pages/settings_sections.dart';
import 'package:keycase/pages/sheets.dart';

import 'support/controller_factory.dart';
import 'support/hosts.dart';

List<String?> recordHaptics() {
  final calls = <String?>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      final arguments = call.arguments;
      calls.add(arguments is String ? arguments : '');
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

void main() {
  testWidgets('底部导航默认触发选择触感，关闭触感后静默', (tester) async {
    final haptics = recordHaptics();
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: const AppShell(),
    );
    expect(test.controller.preferences.hapticFeedback, isTrue);
    expect(haptics, isEmpty);

    await tester.tap(find.byKey(const ValueKey<String>('nav_tokens')));
    await tester.pumpAndSettle();
    expect(haptics, <String?>['HapticFeedbackType.selectionClick']);

    haptics.clear();
    await test.controller.updatePreferencesWith(
      (current) => current.copyWith(hapticFeedback: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav_settings')));
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);

    await test.controller.updatePreferencesWith(
      (current) => current.copyWith(hapticFeedback: true),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('nav_home')));
    await tester.pumpAndSettle();
    expect(haptics, <String?>['HapticFeedbackType.selectionClick']);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('外观页可关闭并重新开启触感，开启后立即预览并持久化', (tester) async {
    final haptics = recordHaptics();
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: const AppearanceSettingsPage(),
    );
    final row = find.byKey(const ValueKey<String>('settings_haptic_feedback'));
    final toggle = find.descendant(of: row, matching: find.byType(Switch));
    expect(find.text('触感反馈'), findsOneWidget);
    expect(tester.widget<Switch>(toggle).value, isTrue);
    haptics.clear();

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(test.controller.preferences.hapticFeedback, isFalse);
    expect(test.preferences.value.hapticFeedback, isFalse);
    expect(tester.widget<Switch>(toggle).value, isFalse);
    expect(haptics, <String?>['HapticFeedbackType.selectionClick']);

    haptics.clear();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(test.controller.preferences.hapticFeedback, isTrue);
    expect(test.preferences.value.hapticFeedback, isTrue);
    expect(tester.widget<Switch>(toggle).value, isTrue);
    expect(haptics, <String?>['HapticFeedbackType.selectionClick']);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('三档触感映射到系统选择、轻击与中击，并受偏好统一控制', (tester) async {
    final haptics = recordHaptics();
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: <Widget>[
              TextButton(
                onPressed: () => KcHaptics.selection(context),
                child: const Text('selection'),
              ),
              TextButton(
                onPressed: () => KcHaptics.light(context),
                child: const Text('light'),
              ),
              TextButton(
                onPressed: () => KcHaptics.medium(context),
                child: const Text('medium'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('selection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('light'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('medium'));
    await tester.pumpAndSettle();
    expect(haptics, <String?>[
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
    ]);

    await test.controller.updatePreferencesWith(
      (current) => current.copyWith(hapticFeedback: false),
    );
    await tester.pumpAndSettle();
    haptics.clear();
    await tester.tap(find.text('selection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('light'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('medium'));
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('复制成功与危险确认按档位反馈，关闭触感后静默', (tester) async {
    final haptics = recordHaptics();
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: <Widget>[
              TextButton(
                onPressed: () => copyToClipboard(
                  context,
                  'secret',
                  clearAfter: Duration.zero,
                ),
                child: const Text('copy'),
              ),
              TextButton(
                onPressed: () {
                  showKcConfirm(
                    context: context,
                    title: '删除条目',
                    message: '该操作不可撤销',
                    confirmLabel: '确认删除',
                    destructive: true,
                  );
                },
                child: const Text('confirm'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('copy'));
    await tester.pumpAndSettle();
    expect(haptics, <String?>['HapticFeedbackType.lightImpact']);

    haptics.clear();
    await tester.tap(find.text('confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(haptics, <String?>['HapticFeedbackType.mediumImpact']);

    await test.controller.updatePreferencesWith(
      (current) => current.copyWith(hapticFeedback: false),
    );
    await tester.pumpAndSettle();
    haptics.clear();
    await tester.tap(find.text('copy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);
    await disposeTestController(tester, test.controller);
  });
}
