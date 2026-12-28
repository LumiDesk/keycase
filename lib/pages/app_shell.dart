import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_theme.dart';
import '../app/feedback.dart';
import '../app/haptics.dart';
import '../app/keycase_controller.dart';
import '../app/keycase_scope.dart';
import '../app/models/models.dart';
import '../common_widgets.dart';
import '../l10n/app_localizations.dart';
import 'detail_page.dart';
import 'editor_page.dart';
import 'home_page.dart';
import 'list_pages.dart';
import 'scan_page.dart';
import 'search_page.dart';
import 'security_page.dart';
import 'settings_page.dart';
import 'trash_page.dart';

/// 已解锁后的主壳：根页面 + 可自定义的底部导航。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  PageController _pages = PageController();
  NavTab _selectedTab = NavTab.home;
  List<NavTab> _tabs = kcDefaultNavTabs;
  String? _tabsSignature;
  bool _tokenDialOpen = false;
  int? _programmaticTarget;

  /// 首页第一次返回后的退出确认窗口；窗口内再次返回才退出应用。
  bool _exitArmed = false;
  Timer? _exitArmTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs = visibleNavTabs(KeyCaseScope.of(context).preferences);
    final signature = tabs.map((tab) => tab.name).join(',');
    if (signature == _tabsSignature) return;
    _tabsSignature = signature;
    _tabs = tabs;
    if (!tabs.contains(_selectedTab)) {
      _selectedTab = tabs.first;
      _tokenDialOpen = false;
    }
    final oldPages = _pages;
    _pages = PageController(initialPage: tabs.indexOf(_selectedTab));
    _programmaticTarget = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => oldPages.dispose());
  }

  @override
  void dispose() {
    _exitArmTimer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _resetExitArm() {
    _exitArmTimer?.cancel();
    _exitArmTimer = null;
    _exitArmed = false;
  }

  void _goToTab(NavTab tab) {
    _resetExitArm();
    final index = _tabs.indexOf(tab);
    if (index < 0) return;
    setState(() {
      _selectedTab = tab;
      _tokenDialOpen = false;
    });
    _programmaticTarget = index;
    unawaited(
      _pages
          .animateToPage(
            index,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (mounted && _programmaticTarget == index) {
              _programmaticTarget = null;
            }
          }),
    );
  }

  void _closeTokenDial() {
    if (!_tokenDialOpen) return;
    setState(() => _tokenDialOpen = false);
  }

  /// 系统返回键：外部页面由各自路由处理；这里只处理主壳。
  void _handleBack(bool didPop, Object? result) {
    if (didPop) return;
    if (_tokenDialOpen) {
      _closeTokenDial();
      return;
    }
    if (_tabs.contains(NavTab.home) && _selectedTab != NavTab.home) {
      _resetExitArm();
      _goToTab(NavTab.home);
      return;
    }
    if (_exitArmed) {
      _resetExitArm();
      unawaited(SystemNavigator.pop());
      return;
    }
    _exitArmed = true;
    _exitArmTimer?.cancel();
    _exitArmTimer = Timer(const Duration(seconds: 2), _resetExitArm);
    KcFeedbackScope.maybeOf(context)
        ?.show(AppLocalizations.of(context).pressBackAgainToExit);
  }

  Future<void> _openItem(VaultItem item) async {
    _resetExitArm();
    _closeTokenDial();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ItemDetailPage(itemId: item.id)),
    );
  }

  Future<void> _openSearch() async {
    _resetExitArm();
    _closeTokenDial();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SearchPage()));
  }

  Future<void> _openSecurity() async {
    _resetExitArm();
    _closeTokenDial();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SecurityPage()));
  }

  Future<void> _openEditor({
    ItemKind kind = ItemKind.login,
    String? itemId,
  }) async {
    _resetExitArm();
    _closeTokenDial();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItemEditorPage(kind: kind, itemId: itemId),
      ),
    );
  }

  void _openTokenScan() {
    _resetExitArm();
    _closeTokenDial();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const TokenScanPage()));
  }

  void _openManualToken() {
    _resetExitArm();
    _closeTokenDial();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ItemEditorPage(kind: ItemKind.totp),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = KeyCaseScope.of(context);
    final l10n = AppLocalizations.of(context);
    final navBarStyle = controller.preferences.navBarStyle;

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: _handleBack,
      child: Scaffold(
        body: Stack(
          children: <Widget>[
            PageView(
              key: ValueKey<String>('shell_pages_${_tabsSignature ?? ''}'),
              controller: _pages,
              onPageChanged: (index) {
                if (_programmaticTarget != null &&
                    index != _programmaticTarget) {
                  return;
                }
                _programmaticTarget = null;
                _resetExitArm();
                if (index < 0 || index >= _tabs.length) return;
                setState(() {
                  _selectedTab = _tabs[index];
                  _tokenDialOpen = false;
                });
              },
              children: <Widget>[
                for (final tab in _tabs) _pageFor(tab, controller),
              ],
            ),
            if (_tokenDialOpen)
              Positioned.fill(
                child: GestureDetector(
                  key: const ValueKey<String>('token_dial_barrier'),
                  behavior: HitTestBehavior.translucent,
                  onTap: _closeTokenDial,
                ),
              ),
          ],
        ),
        floatingActionButton: switch (_selectedTab) {
          NavTab.logins => FloatingActionButton(
            key: const ValueKey<String>('login_add_fab'),
            heroTag: 'login_add_fab',
            onPressed: () {
              KcHaptics.light(context);
              _openEditor();
            },
            tooltip: l10n.editorNewLogin,
            child: const Icon(Icons.add_rounded),
          ),
          NavTab.tokens => KcSpeedDial(
            expanded: _tokenDialOpen,
            onToggle: () => setState(() => _tokenDialOpen = !_tokenDialOpen),
            tooltip: l10n.editorNewToken,
            expandedTooltip: l10n.actionClose,
            actions: <KcSpeedDialAction>[
              KcSpeedDialAction(
                id: 'scan',
                label: l10n.tokenAddScan,
                icon: Icons.qr_code_scanner_rounded,
                onPressed: _openTokenScan,
              ),
              KcSpeedDialAction(
                id: 'manual',
                label: l10n.tokenAddManual,
                icon: Icons.keyboard_rounded,
                onPressed: _openManualToken,
              ),
            ],
          ),
          _ => null,
        },
        bottomNavigationBar: navBarStyle == NavBarStyle.floating
            ? _buildFloatingNav(l10n)
            : _buildNav(l10n),
      ),
    );
  }

  Widget _pageFor(NavTab tab, KeyCaseController controller) {
    return switch (tab) {
      NavTab.home => HomePage(
        onOpenItem: _openItem,
        onOpenSearch: _openSearch,
        onOpenSecurity: _openSecurity,
        onBrowseLogins: () => _openEditor(),
      ),
      NavTab.logins => LoginsPage(onOpenItem: _openItem, onAdd: _openEditor),
      NavTab.tokens => TokensPage(
        onOpenItem: _openItem,
        onAdd: _openManualToken,
        onScan: _openTokenScan,
      ),
      NavTab.settings => SettingsPage(
        onLock: controller.lock,
        onOpenTrash: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const TrashPage())),
        onOpenSecurity: _openSecurity,
      ),
    };
  }

  Widget _buildNav(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return DecoratedBox(
      key: const ValueKey<String>('standard_nav_bar'),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: _navigationBar(l10n),
    );
  }

  /// 悬浮样式：脱离屏幕边缘的实色胶囊，仅显示图标与选中指示块。
  Widget _buildFloatingNav(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return SafeArea(
      key: const ValueKey<String>('floating_nav_bar'),
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kcRadiusPill),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: theme.colorScheme.shadow.withValues(alpha: 0.22),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: kcElevatedSurfaceColor(theme.brightness),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: StadiumBorder(
            side: BorderSide(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: _navigationBar(l10n, floating: true),
        ),
      ),
    );
  }

  Widget _navigationBar(AppLocalizations l10n, {bool floating = false}) {
    final theme = Theme.of(context);
    final tabs = _tabs;
    final selected = tabs.indexOf(_selectedTab);
    return NavigationBar(
      height: 64,
      backgroundColor: floating
          ? Colors.transparent
          : theme.colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelBehavior: floating
          ? NavigationDestinationLabelBehavior.alwaysHide
          : NavigationDestinationLabelBehavior.alwaysShow,
      selectedIndex: selected,
      onDestinationSelected: (index) {
        KcHaptics.selection(context);
        _goToTab(tabs[index]);
      },
      destinations: <Widget>[for (final tab in tabs) _destination(tab, l10n)],
    );
  }

  Widget _destination(NavTab tab, AppLocalizations l10n) {
    final (IconData icon, IconData selectedIcon, String label) = switch (tab) {
      NavTab.home => (Icons.home_outlined, Icons.home_rounded, l10n.navHome),
      NavTab.logins => (Icons.key_outlined, Icons.key_rounded, l10n.navLogins),
      NavTab.tokens => (
        Icons.schedule_outlined,
        Icons.schedule_rounded,
        l10n.navTokens,
      ),
      NavTab.settings => (
        Icons.settings_outlined,
        Icons.settings_rounded,
        l10n.navSettings,
      ),
    };
    return NavigationDestination(
      key: ValueKey<String>('nav_${tab.name}'),
      icon: Icon(icon),
      selectedIcon: Icon(selectedIcon),
      label: label,
      tooltip: label,
    );
  }
}
