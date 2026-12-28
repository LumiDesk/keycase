import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keycase/app/models/models.dart';
import 'package:keycase/pages/settings_page.dart';
import 'package:keycase/pages/settings_sections.dart';

import 'support/controller_factory.dart';
import 'support/hosts.dart';

SettingsPage settingsPage() =>
    SettingsPage(onLock: () {}, onOpenTrash: () {}, onOpenSecurity: () {});

Future<void> openCategory(WidgetTester tester, String id) async {
  final category = find.byKey(ValueKey<String>('settings_open_$id'));
  await tester.ensureVisible(category);
  await tester.tap(category);
  await tester.pumpAndSettle();
}

Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back_rounded));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('设置首页按类别进入二级页，不直接展示具体设置行', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(tester, controller: test.controller, page: settingsPage());

    for (final id in <String>[
      'appearance',
      'security',
      'tokens',
      'icons',
      'data',
      'about',
    ]) {
      expect(find.byKey(ValueKey<String>('settings_open_$id')), findsOneWidget);
    }
    expect(find.text('显示模式'), findsNothing);

    final pages = <(String, Type, String)>[
      ('appearance', AppearanceSettingsPage, '显示模式'),
      ('security', SecuritySettingsPage, '修改主密码'),
      ('tokens', TokenSettingsPage, '换码动画'),
      ('data', DataBackupSettingsPage, '导出加密备份'),
      ('about', AboutSettingsPage, 'GitHub'),
    ];
    for (final (id, type, representative) in pages) {
      await openCategory(tester, id);
      expect(find.byType(type), findsOneWidget);
      expect(find.text(representative), findsOneWidget);
      expect(find.byType(SettingsPage), findsNothing);
      await goBack(tester);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byType(type), findsNothing);
    }
    await disposeTestController(tester, test.controller);
  });

  testWidgets('外观页按全局与底部导航栏分组', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(tester, controller: test.controller, page: settingsPage());
    await openCategory(tester, 'appearance');

    expect(find.text('全局'), findsOneWidget);
    expect(find.text('显示模式'), findsOneWidget);
    expect(find.text('主题色'), findsOneWidget);
    expect(find.text('语言'), findsOneWidget);
    expect(find.text('底部导航栏'), findsOneWidget);
    expect(find.text('导航栏样式'), findsOneWidget);
    expect(find.text('页签'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('全局')).dy <
          tester.getTopLeft(find.text('显示模式')).dy,
      isTrue,
    );
    expect(
      tester.getTopLeft(find.text('显示模式')).dy <
          tester.getTopLeft(find.text('底部导航栏')).dy,
      isTrue,
    );
    expect(
      tester.getTopLeft(find.text('底部导航栏')).dy <
          tester.getTopLeft(find.text('导航栏样式')).dy,
      isTrue,
    );
    expect(find.byIcon(Icons.text_fields_rounded), findsNothing);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('外观页可切换导航栏样式并写入偏好', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(tester, controller: test.controller, page: settingsPage());
    await openCategory(tester, 'appearance');
    expect(find.text('标准'), findsOneWidget);

    await tester.tap(find.text('导航栏样式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('悬浮').last);
    await tester.pumpAndSettle();

    expect(test.controller.preferences.navBarStyle, NavBarStyle.floating);
    expect(test.preferences.value.navBarStyle, NavBarStyle.floating);
    expect(find.text('悬浮'), findsOneWidget);
    expect(find.text('标准'), findsNothing);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('安全二级页的立即锁定使用传入回调', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');
    var locked = false;

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: SettingsPage(
        onLock: () => locked = true,
        onOpenTrash: () {},
        onOpenSecurity: () {},
      ),
    );
    await openCategory(tester, 'security');
    await tester.tap(find.text('立即锁定'));
    await tester.pump();

    expect(locked, isTrue);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('数据与备份页显示回收站条数', (tester) async {
    final trashed = testLogin(title: '旧账号')
        .copyWith(deletedAt: DateTime.utc(2026, 1, 2));
    final test = makeController(items: <VaultItem>[trashed]);
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(tester, controller: test.controller, page: settingsPage());
    await openCategory(tester, 'data');
    await tester.scrollUntilVisible(
      find.text('回收站'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('共 1 条'), findsOneWidget);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('空回收站显示暂无，关于页包含 GitHub 链接', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(tester, controller: test.controller, page: settingsPage());
    await openCategory(tester, 'data');
    await tester.scrollUntilVisible(
      find.text('回收站'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('暂无'), findsOneWidget);

    await goBack(tester);
    await openCategory(tester, 'about');
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('github.com/LumiDesk/keycase'), findsOneWidget);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('令牌页的换码动画可切换并写进偏好', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(tester, controller: test.controller, page: settingsPage());
    await openCategory(tester, 'tokens');
    expect(find.text('飘散'), findsOneWidget);

    await tester.tap(find.text('换码动画'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('滚动').last);
    await tester.pumpAndSettle();

    expect(test.controller.preferences.codeAnimation, CodeAnimation.roll);
    expect(find.text('滚动'), findsOneWidget);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('取消 Aegis 密码输入后不会导入明文导出', (tester) async {
    final test = makeController(items: <VaultItem>[testLogin()]);
    await test.controller.bootstrap();
    await test.controller.unlock('pw');
    test.backups.importBytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode(<String, Object?>{
          'version': 1,
          'db': <String, Object?>{
            'entries': <Object?>[
              <String, Object?>{
                'type': 'totp',
                'name': 'alice',
                'issuer': 'Example',
                'info': <String, Object?>{'secret': 'JBSWY3DPEHPK3PXP'},
              },
            ],
          },
        }),
      ),
    );

    await pumpKcPage(tester, controller: test.controller, page: settingsPage());
    await openCategory(tester, 'data');
    await tester.scrollUntilVisible(
      find.text('从 Aegis 导入'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('从 Aegis 导入'));
    await tester.pumpAndSettle();
    expect(find.text('Aegis 备份密码'), findsOneWidget);

    await tester.tap(find.text('取消').last);
    await tester.pumpAndSettle();

    expect(test.controller.state.activeItems, hasLength(1));
    expect(test.controller.state.notice, isNull);
    await disposeTestController(tester, test.controller);
  });
}
