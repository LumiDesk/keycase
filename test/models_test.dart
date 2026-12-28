import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:keycase/app/data/preferences_store.dart';
import 'package:keycase/app/icons/icon_packs.dart';
import 'package:keycase/app/models/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppPreferences', () {
    test('默认开启防截屏、剪贴板清除与触感反馈', () {
      const prefs = AppPreferences();
      expect(prefs.secureScreen, isTrue);
      expect(prefs.clipboardAutoClear, isTrue);
      expect(prefs.hapticFeedback, isTrue);

      final restored = AppPreferences.fromJson(<String, Object?>{});
      expect(restored.secureScreen, isTrue);
      expect(restored.clipboardAutoClear, isTrue);
      expect(restored.hapticFeedback, isTrue);
    });

    test('全部字段 JSON 往返', () {
      const original = AppPreferences(
        themeMode: ThemeModePreference.dark,
        colorMode: ThemeColorMode.custom,
        presetIndex: 3,
        customColorValue: 0xFF123456,
        showTokenCodes: false,
        showNextToken: true,
        hapticFeedback: false,
        secureScreen: true,
        clipboardAutoClear: false,
        autoLockSeconds: 60,
        codeGrouping: CodeGrouping.four,
        codeAnimation: CodeAnimation.roll,
        navBarStyle: NavBarStyle.floating,
        navTabOrder: <NavTab>[
          NavTab.tokens,
          NavTab.home,
          NavTab.logins,
          NavTab.settings,
        ],
        hiddenNavTabs: <NavTab>[NavTab.home, NavTab.logins],
        languageCode: 'en',
        biometricEnabled: true,
        autoSnapshot: true,
        backupTreeUri: 'content://tree',
        backupFolderName: 'Backups',
        lastBackupAt: 123456789,
        webdavConfigured: true,
        webdavAutoUpload: true,
        webdavPending: true,
        webdavBackupScope: '0123abcd',
        webdavScopeVaultId: 'vault-1',
        webdavLastBackupAt: 987654321,
        webdavLastError: 'timeout',
      );

      final restored = AppPreferences.fromJson(original.toJson());

      expect(restored.themeMode, ThemeModePreference.dark);
      expect(restored.colorMode, ThemeColorMode.custom);
      expect(restored.presetIndex, 3);
      expect(restored.customColorValue, 0xFF123456);
      expect(restored.showTokenCodes, isFalse);
      expect(restored.showNextToken, isTrue);
      expect(restored.hapticFeedback, isFalse);
      expect(restored.secureScreen, isTrue);
      expect(restored.clipboardAutoClear, isFalse);
      expect(restored.autoLockSeconds, 60);
      expect(restored.codeGrouping, CodeGrouping.four);
      expect(restored.codeAnimation, CodeAnimation.roll);
      expect(restored.navBarStyle, NavBarStyle.floating);
      expect(restored.navTabOrder, <NavTab>[
        NavTab.tokens,
        NavTab.home,
        NavTab.logins,
        NavTab.settings,
      ]);
      expect(restored.hiddenNavTabs, <NavTab>[NavTab.home, NavTab.logins]);
      expect(restored.languageCode, 'en');
      expect(restored.biometricEnabled, isTrue);
      expect(restored.autoSnapshot, isTrue);
      expect(restored.backupTreeUri, 'content://tree');
      expect(restored.backupFolderName, 'Backups');
      expect(restored.lastBackupAt, 123456789);
      expect(restored.webdavConfigured, isTrue);
      expect(restored.webdavAutoUpload, isTrue);
      expect(restored.webdavPending, isTrue);
      expect(restored.webdavBackupScope, '0123abcd');
      expect(restored.webdavScopeVaultId, 'vault-1');
      expect(restored.webdavLastBackupAt, 987654321);
      expect(restored.webdavLastError, 'timeout');
      final json = original.toJson();
      expect(json.values.whereType<String>(), isNot(contains('secret')));
    });

    test('未知枚举值回落到默认值', () {
      final restored = AppPreferences.fromJson(<String, Object?>{
        'themeMode': 'unknown',
        'colorMode': 'unknown',
        'codeGrouping': 'unknown',
        'codeAnimation': 'unknown',
        'presetIndex': null,
      });

      expect(restored.themeMode, ThemeModePreference.system);
      expect(restored.colorMode, ThemeColorMode.preset);
      expect(restored.codeGrouping, CodeGrouping.auto);
      expect(restored.codeAnimation, CodeAnimation.dust);
      expect(restored.presetIndex, 0);
    });

    test('字段类型错误逐项回落而不抛异常', () {
      final restored = AppPreferences.fromJson(<String, Object?>{
        'presetIndex': 'oops',
        'showTokenCodes': 1,
        'hapticFeedback': 0,
        'autoLockSeconds': 999,
        'customColorValue': 'bad',
        'backupTreeUri': 42,
        'themeMode': 3,
        'webdavConfigured': 'yes',
        'webdavAutoUpload': 1,
        'webdavPending': null,
        'webdavBackupScope': 99,
        'webdavLastError': false,
      });
      expect(restored.presetIndex, 0);
      expect(restored.showTokenCodes, isTrue);
      expect(restored.hapticFeedback, isTrue);
      expect(restored.autoLockSeconds, 0);
      expect(restored.customColorValue, 0xFF2563EB);
      expect(restored.backupTreeUri, '');
      expect(restored.themeMode, ThemeModePreference.system);
      expect(restored.webdavConfigured, isFalse);
      expect(restored.webdavAutoUpload, isFalse);
      expect(restored.webdavPending, isFalse);
      expect(restored.webdavBackupScope, '');
      expect(restored.webdavLastError, '');
    });

    test('页签偏好容错，设置固定在最后且不可隐藏', () {
      const defaults = AppPreferences();
      expect(defaults.navBarStyle, NavBarStyle.standard);
      expect(defaults.navTabOrder, kcDefaultNavTabs);
      expect(defaults.hiddenNavTabs, isEmpty);

      final restored = AppPreferences.fromJson(<String, Object?>{
        'navBarStyle': 'unknown',
        'navTabOrder': <Object?>['tokens', 'tokens', 'bogus', 42],
        'hiddenNavTabs': <Object?>['settings', 'home', 'home', true],
      });
      expect(restored.navBarStyle, NavBarStyle.standard);
      expect(restored.navTabOrder, <NavTab>[
        NavTab.tokens,
        NavTab.home,
        NavTab.logins,
        NavTab.settings,
      ]);
      expect(restored.hiddenNavTabs, <NavTab>[NavTab.home]);
      expect(visibleNavTabs(restored), <NavTab>[
        NavTab.tokens,
        NavTab.logins,
        NavTab.settings,
      ]);

      final invalid = AppPreferences.fromJson(<String, Object?>{
        'navTabOrder': 'home',
        'hiddenNavTabs': 'home',
      });
      expect(invalid.navTabOrder, kcDefaultNavTabs);
      expect(invalid.hiddenNavTabs, isEmpty);

      final copied = defaults.copyWith(
        hiddenNavTabs: <NavTab>[NavTab.settings, NavTab.tokens, NavTab.tokens],
      );
      expect(copied.hiddenNavTabs, <NavTab>[NavTab.tokens]);

      final settingsFirst = AppPreferences.fromJson(<String, Object?>{
        'navTabOrder': <Object?>['settings', 'tokens', 'logins', 'home'],
      });
      expect(settingsFirst.navTabOrder, <NavTab>[
        NavTab.tokens,
        NavTab.logins,
        NavTab.home,
        NavTab.settings,
      ]);
      expect(
        normalizeNavTabOrder(<NavTab>[NavTab.settings, NavTab.tokens]),
        <NavTab>[NavTab.tokens, NavTab.home, NavTab.logins, NavTab.settings],
      );
    });

    test('页签排序按 onReorderItem 的最终索引移动，设置固定在最后', () {
      expect(reorderNavTabs(kcDefaultNavTabs, 0, 2), <NavTab>[
        NavTab.logins,
        NavTab.tokens,
        NavTab.home,
        NavTab.settings,
      ]);
      expect(reorderNavTabs(kcDefaultNavTabs, 2, 0), <NavTab>[
        NavTab.tokens,
        NavTab.home,
        NavTab.logins,
        NavTab.settings,
      ]);
      expect(reorderNavTabs(kcDefaultNavTabs, 1, 1), kcDefaultNavTabs);
      expect(reorderNavTabs(kcDefaultNavTabs, 0, 99), <NavTab>[
        NavTab.logins,
        NavTab.tokens,
        NavTab.home,
        NavTab.settings,
      ]);
      expect(reorderNavTabs(kcDefaultNavTabs, 9, 0), kcDefaultNavTabs);
      expect(
        reorderNavTabs(
          <NavTab>[NavTab.settings, NavTab.tokens, NavTab.tokens],
          0,
          1,
        ),
        <NavTab>[NavTab.home, NavTab.tokens, NavTab.logins, NavTab.settings],
      );
    });
  });

  group('PreferencesStore', () {
    test('保存后可重新读取，键固定', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final store = PreferencesStore();
      await store.save(const AppPreferences(languageCode: 'en'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PreferencesStore.storageKey), isNotNull);

      final loaded = await store.load();
      expect(loaded.languageCode, 'en');
    });

    test('损坏 JSON 回落到默认偏好', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesStore.storageKey: '{broken',
      });

      final loaded = await PreferencesStore().load();

      expect(loaded.languageCode, '');
      expect(loaded.showTokenCodes, isTrue);
    });

    test('合法 JSON 的字段类型损坏也回落到默认偏好', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesStore.storageKey: jsonEncode(<String, Object?>{
          'presetIndex': 'oops',
          'showTokenCodes': 1,
        }),
      });

      final loaded = await PreferencesStore().load();

      expect(loaded.presetIndex, 0);
      expect(loaded.showTokenCodes, isTrue);
    });

    test('clear 删除存储键', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesStore.storageKey: jsonEncode(
          const AppPreferences().toJson(),
        ),
      });
      final store = PreferencesStore();

      await store.clear();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(PreferencesStore.storageKey), isFalse);
    });
  });

  group('IconRef', () {
    test('自定义图片 base64 可解码并缓存', () {
      final bytes = base64Encode(<int>[1, 2, 3, 4]);
      final ref = IconRef(
        kind: IconRef.kindCustom,
        name: 'custom',
        data: bytes,
      );

      expect(ref.isCustom, isTrue);
      expect(ref.imageBytes, <int>[1, 2, 3, 4]);
      expect(ref.imageBytes, same(ref.imageBytes));
    });

    test('非法 base64 返回空字节，内置图标的 isBuiltin 为真', () {
      final broken = IconRef(
        kind: IconRef.kindCustom,
        name: 'custom',
        data: 'not-base64!',
      );
      final builtin = IconRef(name: 'github');

      expect(broken.imageBytes, isEmpty);
      expect(builtin.isBuiltin, isTrue);
      expect(builtin.isCustom, isFalse);
      expect(IconRef.fromJson(builtin.toJson()), builtin);
    });

    test('图标匹配规范化去掉大小写与非字母数字', () {
      expect(normalizeIconKey('GitHub Enterprise'), 'githubenterprise');
      expect(normalizeIconKey('  AWS_Console  '), 'awsconsole');
    });
  });

  group('VaultData', () {
    test('activeItems 与 trashedItems 分离', () {
      final now = DateTime.utc(2026, 1, 1);
      final data = VaultData(
        vaultId: 'v',
        createdAt: now,
        items: <VaultItem>[
          VaultItem.loginItem(
            id: 'a',
            title: 'A',
            createdAt: now,
            updatedAt: now,
          ),
          VaultItem.loginItem(
            id: 'b',
            title: 'B',
            createdAt: now,
            updatedAt: now,
            deletedAt: now,
          ),
        ],
      );

      expect(data.activeItems.single.id, 'a');
      expect(data.trashedItems.single.id, 'b');
      expect(data.itemById('b')?.isDeleted, isTrue);
      expect(data.itemById('missing'), isNull);
    });
  });

  group('TotpSecret JSON', () {
    test('未知类型与算法回落到默认值，密钥统一大写', () {
      final secret = TotpSecret.fromJson(<String, Object?>{
        'type': 'unknown',
        'algorithm': 'sha999',
        'secret': 'jbswy3dp ehpk3pxp',
        'digits': 8,
        'period': 60,
      });

      expect(secret.type, OtpType.totp);
      expect(secret.algorithm, OtpHashAlgorithm.sha1);
      expect(secret.secret, 'JBSWY3DPEHPK3PXP');
      expect(secret.digits, 8);
      expect(secret.period, 60);
    });
  });

  group('v2 VaultItem', () {
    final now = DateTime.utc(2026, 1, 1);

    test('登录项往返保留多 URL、备注与图标', () {
      final original = VaultItem.loginItem(
        id: 'login',
        title: 'GitHub',
        login: const LoginData(
          username: 'alice',
          password: 'secret',
          urls: <String>['https://github.com', 'https://gist.github.com'],
          notes: 'note',
        ),
        favorite: true,
        icon: const IconRef(name: 'GitHub'),
        createdAt: now,
        updatedAt: now,
      );

      final restored = VaultItem.fromJson(original.toJson());
      expect(restored.kind, ItemKind.login);
      expect(restored.login?.username, 'alice');
      expect(restored.urls, <String>[
        'https://github.com',
        'https://gist.github.com',
      ]);
      expect(restored.token, isNull);
      expect(restored.icon?.name, 'GitHub');
      expect(restored.favorite, isTrue);
    });

    test('令牌往返保留 account/notes，Steam 参数归一化', () {
      final original = VaultItem.tokenItem(
        id: 'token',
        title: 'Steam',
        token: const TokenData(
          secret: TotpSecret(
            type: OtpType.steam,
            secret: 'MZXW6YTBOI',
            digits: 8,
            period: 60,
          ),
          account: 'alice',
          notes: 'steam note',
        ),
        createdAt: now,
        updatedAt: now,
      );

      final restored = VaultItem.fromJson(original.toJson());
      expect(restored.kind, ItemKind.totp);
      expect(restored.login, isNull);
      expect(restored.totp?.type, OtpType.steam);
      expect(restored.totp?.digits, 5);
      expect(restored.totp?.period, 30);
      expect(restored.totp?.algorithm, OtpHashAlgorithm.sha1);
      expect(restored.username, 'alice');
      expect(restored.notes, 'steam note');
    });

    test('登录项带 totp 或令牌带 login 都拒绝', () {
      final login = VaultItem.loginItem(
        id: 'login',
        title: 'L',
        createdAt: now,
        updatedAt: now,
      ).toJson()..['totp'] = <String, Object?>{};
      expect(() => VaultItem.fromJson(login), throwsFormatException);

      final token = VaultItem.tokenItem(
        id: 'token',
        title: 'T',
        token: const TokenData(secret: TotpSecret(secret: 'JBSWY3DPEHPK3PXP')),
        createdAt: now,
        updatedAt: now,
      ).toJson()..['login'] = <String, Object?>{};
      expect(() => VaultItem.fromJson(token), throwsFormatException);
    });

    test('VaultData 拒绝 v1 schema', () {
      expect(
        () => VaultData.fromJson(<String, Object?>{
          'schemaVersion': 1,
          'vaultId': 'v',
          'createdAt': now.toIso8601String(),
          'items': <Object?>[],
        }),
        throwsFormatException,
      );
    });

    test('VaultData 拒绝非列表条目或混入非对象元素', () {
      for (final items in <Object?>[
        'bad',
        <Object?>[null],
        <Object?>[42],
      ]) {
        expect(
          () => VaultData.fromJson(<String, Object?>{
            'schemaVersion': VaultData.currentSchemaVersion,
            'vaultId': 'v',
            'createdAt': now.toIso8601String(),
            'items': items,
          }),
          throwsFormatException,
          reason: '$items',
        );
      }
    });
  });
}
