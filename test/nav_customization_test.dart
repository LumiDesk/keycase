import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keycase/app/models/models.dart';
import 'package:keycase/common_widgets.dart';
import 'package:keycase/pages/app_shell.dart';
import 'package:keycase/pages/nav_tabs_settings_page.dart';
import 'package:keycase/pages/settings_page.dart';
import 'package:keycase/pages/settings_sections.dart';

import 'support/controller_factory.dart';
import 'support/hosts.dart';

Finder _navSwitch(String tab) => find.descendant(
  of: find.byKey(ValueKey<String>('nav_tab_switch_$tab')),
  matching: find.byType(Switch),
);

void main() {
  testWidgets('底部导航按偏好排序并隐藏页签，设置固定在最后且始终保留', (tester) async {
    final test = makeController(
      preferences: const AppPreferences(
        navTabOrder: <NavTab>[
          NavTab.settings,
          NavTab.tokens,
          NavTab.home,
          NavTab.logins,
        ],
        hiddenNavTabs: <NavTab>[NavTab.home, NavTab.settings],
      ),
    );
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: const AppShell(),
    );

    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.destinations.length, 3);
    expect(bar.selectedIndex, 0);
    expect(find.byKey(const ValueKey<String>('nav_home')), findsNothing);
    expect(find.byKey(const ValueKey<String>('nav_tokens')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('nav_settings')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('nav_logins')), findsOneWidget);

    final tokensX = tester
        .getCenter(find.byKey(const ValueKey<String>('nav_tokens')))
        .dx;
    final settingsX = tester
        .getCenter(find.byKey(const ValueKey<String>('nav_settings')))
        .dx;
    final loginsX = tester
        .getCenter(find.byKey(const ValueKey<String>('nav_logins')))
        .dx;
    expect(tokensX < loginsX && loginsX < settingsX, isTrue);
    // 首页被隐藏时，首个可见页签令牌作为起始页并显示它的速拨按钮。
    expect(
      find.byKey(const ValueKey<String>('kc_speed_dial_toggle')),
      findsOneWidget,
    );
    expect(visibleNavTabs(test.controller.preferences), <NavTab>[
      NavTab.tokens,
      NavTab.logins,
      NavTab.settings,
    ]);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('页签设置只列可自定义页签，拖动与开关写入偏好', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: const AppearanceSettingsPage(),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('settings_open_nav_tabs')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavTabsSettingsPage), findsOneWidget);

    for (final tab in <String>['home', 'logins', 'tokens']) {
      expect(find.byKey(ValueKey<String>('nav_tab_row_$tab')), findsOneWidget);
    }
    expect(
      find.byKey(const ValueKey<String>('nav_tab_row_settings')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('nav_tab_switch_settings')),
      findsNothing,
    );
    expect(find.text('拖动右侧手柄调整顺序，关闭不需要的页签。'), findsOneWidget);
    expect(find.text('设置页签始终排在最后'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('拖动右侧手柄调整顺序，关闭不需要的页签。')).dy,
      greaterThan(
        tester
            .getBottomLeft(
              find.byKey(const ValueKey<String>('nav_tab_row_tokens')),
            )
            .dy,
      ),
    );

    // 拖拽区域在开关左侧，开关贴近行尾与其它设置行一致。
    final homeHandle = find.descendant(
      of: find.byKey(const ValueKey<String>('nav_tab_row_home')),
      matching: find.byIcon(Icons.drag_handle_rounded),
    );
    final handleX = tester.getCenter(homeHandle).dx;
    final switchX = tester.getCenter(_navSwitch('home')).dx;
    expect(handleX < switchX, isTrue);
    expect(
      switchX,
      greaterThan(tester.getCenter(find.byType(KcCard).first).dx),
    );

    await tester.tap(_navSwitch('home'));
    await tester.pumpAndSettle();
    expect(test.controller.preferences.hiddenNavTabs, <NavTab>[NavTab.home]);
    expect(test.preferences.value.hiddenNavTabs, <NavTab>[NavTab.home]);
    expect(tester.widget<Switch>(_navSwitch('home')).value, isFalse);

    // 轻点拖拽柄不应顺带切换开关。
    await tester.tap(homeHandle);
    await tester.pumpAndSettle();
    expect(test.controller.preferences.hiddenNavTabs, <NavTab>[NavTab.home]);

    final gesture = await tester.startGesture(tester.getCenter(homeHandle));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveTo(
      tester.getBottomLeft(
            find.byKey(const ValueKey<String>('nav_tab_row_tokens')),
          ) +
          const Offset(0, 80),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(test.controller.preferences.navTabOrder, <NavTab>[
      NavTab.logins,
      NavTab.tokens,
      NavTab.home,
      NavTab.settings,
    ]);
    expect(test.preferences.value.navTabOrder, <NavTab>[
      NavTab.logins,
      NavTab.tokens,
      NavTab.home,
      NavTab.settings,
    ]);

    await tester.tap(_navSwitch('home'));
    await tester.pumpAndSettle();
    expect(test.controller.preferences.hiddenNavTabs, isEmpty);
    await disposeTestController(tester, test.controller);
  });

  testWidgets('悬浮样式使用胶囊底栏并隐藏文字标签', (tester) async {
    final test = makeController(
      preferences: const AppPreferences(navBarStyle: NavBarStyle.floating),
    );
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: const AppShell(),
    );
    expect(
      find.byKey(const ValueKey<String>('floating_nav_bar')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('standard_nav_bar')),
      findsNothing,
    );
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.labelBehavior, NavigationDestinationLabelBehavior.alwaysHide);
    final destination = tester.widget<NavigationDestination>(
      find.byKey(const ValueKey<String>('nav_tokens')),
    );
    expect(destination.label, '令牌');
    expect(destination.tooltip, '令牌');

    await test.controller.updatePreferencesWith(
      (current) => current.copyWith(navBarStyle: NavBarStyle.standard),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('standard_nav_bar')),
      findsOneWidget,
    );
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).labelBehavior,
      NavigationDestinationLabelBehavior.alwaysShow,
    );
    await disposeTestController(tester, test.controller);
  });

  testWidgets('排序后当前页签保持不变；首页隐藏时返回不再回首页', (tester) async {
    final test = makeController();
    await test.controller.bootstrap();
    await test.controller.unlock('pw');

    await pumpKcPage(
      tester,
      controller: test.controller,
      page: const AppShell(),
    );
    await tester.tap(find.byKey(const ValueKey<String>('nav_settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );

    await test.controller.updatePreferencesWith(
      (current) => current.copyWith(
        navTabOrder: <NavTab>[
          NavTab.settings,
          NavTab.tokens,
          NavTab.home,
          NavTab.logins,
        ],
        hiddenNavTabs: <NavTab>[NavTab.home],
        navBarStyle: NavBarStyle.floating,
      ),
    );
    await tester.pumpAndSettle();
    var bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.destinations.length, 3);
    // 设置固定在最后，当前页签仍是设置。
    expect(bar.selectedIndex, 2);
    expect(find.byType(SettingsPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 2);
    expect(find.byType(SettingsPage), findsOneWidget);

    await test.controller.updatePreferencesWith(
      (current) =>
          current.copyWith(hiddenNavTabs: <NavTab>[NavTab.home, NavTab.tokens]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('nav_tokens')), findsNothing);
    bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.destinations, hasLength(2));
    expect(bar.selectedIndex, 1);
    await disposeTestController(tester, test.controller);
  });
}
