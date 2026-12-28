import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/haptics.dart';
import '../app/keycase_scope.dart';
import '../app/models/models.dart';
import '../common_widgets.dart';
import '../l10n/app_localizations.dart';

/// 底部导航页签设置：拖动排序、开关显示；设置页签固定排在最后，不进入列表。
class NavTabsSettingsPage extends StatelessWidget {
  const NavTabsSettingsPage({super.key});

  static List<NavTab> _reorderableTabs(AppPreferences preferences) {
    return normalizeNavTabOrder(preferences.navTabOrder)
        .where((tab) => tab != NavTab.settings)
        .toList(growable: false);
  }

  void _setVisible(BuildContext context, NavTab tab, bool visible) {
    final controller = KeyCaseScope.read(context);
    unawaited(
      controller.updatePreferencesWith((current) {
        final nextHidden = <NavTab>{...current.hiddenNavTabs}
          ..removeWhere((item) => item == tab);
        if (!visible) nextHidden.add(tab);
        return current.copyWith(hiddenNavTabs: nextHidden.toList());
      }),
    );
  }

  void _reorder(BuildContext context, int oldIndex, int newIndex) {
    final controller = KeyCaseScope.read(context);
    unawaited(
      controller.updatePreferencesWith(
        (current) => current.copyWith(
          navTabOrder: reorderNavTabs(current.navTabOrder, oldIndex, newIndex),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preferences = KeyCaseScope.of(context).preferences;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tabs = _reorderableTabs(preferences);
    final hidden = preferences.hiddenNavTabs.toSet();

    return Scaffold(
      body: SafeArea(
        child: KcPage(
          child: Column(
            children: <Widget>[
              KcSubHeader(
                title: l10n.navTabsTitle,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 24),
                  buildDefaultDragHandles: false,
                  proxyDecorator: (child, index, animation) => Material(
                    color: Colors.transparent,
                    elevation: 0,
                    child: child,
                  ),
                  itemCount: tabs.length,
                  onReorderItem: (oldIndex, newIndex) =>
                      _reorder(context, oldIndex, newIndex),
                  itemBuilder: (context, index) {
                    final tab = tabs[index];
                    final visible = !hidden.contains(tab);
                    return Padding(
                      key: ValueKey<String>('nav_tab_row_${tab.name}'),
                      padding: const EdgeInsets.fromLTRB(12, 3, 12, 3),
                      child: KcCard(
                        padding: EdgeInsets.zero,
                        child: KcSettingsRow(
                          key: ValueKey<String>('nav_tab_switch_${tab.name}'),
                          icon: _navTabIcon(tab),
                          title: _navTabLabel(tab, l10n),
                          onTap: () => _setVisible(context, tab, !visible),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {},
                                child: Semantics(
                                  label: l10n.navTabDragHandle,
                                  child: ReorderableDragStartListener(
                                    index: index,
                                    child: SizedBox(
                                      width: 44,
                                      height: 48,
                                      child: Icon(
                                        Icons.drag_handle_rounded,
                                        color: kcMutedTextColor(context),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Switch(
                                value: visible,
                                onChanged: (value) {
                                  KcHaptics.selection(context);
                                  _setVisible(context, tab, value);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Column(
                  children: <Widget>[
                    Text(
                      l10n.navTabsHint,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: kcMutedTextColor(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.navTabsSettingsLast,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: kcMutedTextColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _navTabIcon(NavTab tab) => switch (tab) {
  NavTab.home => Icons.home_outlined,
  NavTab.logins => Icons.key_outlined,
  NavTab.tokens => Icons.schedule_outlined,
  NavTab.settings => Icons.settings_outlined,
};

String _navTabLabel(NavTab tab, AppLocalizations l10n) => switch (tab) {
  NavTab.home => l10n.navHome,
  NavTab.logins => l10n.navLogins,
  NavTab.tokens => l10n.navTokens,
  NavTab.settings => l10n.navSettings,
};
