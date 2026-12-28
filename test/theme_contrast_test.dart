import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keycase/app/app_theme.dart';
import 'package:keycase/app/models/models.dart';

void main() {
  test('预设与自定义主色在浅色/深色主题都满足正文对比度', () {
    final preferences = <AppPreferences>[
      for (var i = 0; i < kcAccentPresets.length; i++)
        AppPreferences(colorMode: ThemeColorMode.preset, presetIndex: i),
      for (final value in <int>[0xFFFFFFFF, 0xFF000000, 0xFF808080, 0xFFAAAA00])
        AppPreferences(
          colorMode: ThemeColorMode.custom,
          customColorValue: value,
        ),
    ];
    for (final brightness in Brightness.values) {
      for (final item in preferences) {
        final theme = buildKeyCaseTheme(
          brightness: brightness,
          preferences: item,
        );
        final primary = theme.colorScheme.primary;
        final surface = kcContentSurfaceColor(brightness);
        expect(
          kcContrastRatio(primary, surface),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness $item',
        );
        expect(
          kcContrastRatio(theme.colorScheme.onPrimary, primary),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness $item',
        );
      }
    }
  });

  test('黑白前景选择使用实际对比度而不是固定阈值', () {
    for (final color in <Color>[
      const Color(0xFF808080),
      const Color(0xFFAAAA00),
      const Color(0xFFE84D6A),
    ]) {
      final foreground = kcOnColor(color);
      expect(kcContrastRatio(foreground, color), greaterThanOrEqualTo(4.5));
    }
  });

  test('开关选中态始终使用白色圆点并保持足够对比度', () {
    final preferences = <AppPreferences>[
      const AppPreferences(colorMode: ThemeColorMode.system),
      for (var i = 0; i < kcAccentPresets.length; i++)
        AppPreferences(colorMode: ThemeColorMode.preset, presetIndex: i),
      for (final value in <int>[
        0xFFFFFFFF,
        0xFF000000,
        0xFF808080,
        0xFFAAAA00,
        0xFF2563EB,
      ])
        AppPreferences(
          colorMode: ThemeColorMode.custom,
          customColorValue: value,
        ),
    ];
    const selected = <WidgetState>{WidgetState.selected};
    for (final brightness in Brightness.values) {
      for (final item in preferences) {
        final theme = buildKeyCaseTheme(
          brightness: brightness,
          preferences: item,
        );
        final thumb = theme.switchTheme.thumbColor?.resolve(selected);
        final track = theme.switchTheme.trackColor?.resolve(selected);

        expect(thumb, const Color(0xFFFFFFFF), reason: '$brightness $item');
        expect(track, isNotNull, reason: '$brightness $item');
        expect(
          kcContrastRatio(thumb!, track!),
          greaterThanOrEqualTo(3),
          reason: '$brightness $item',
        );
        expect(
          kcContrastRatio(track, kcContentSurfaceColor(brightness)),
          greaterThanOrEqualTo(3),
          reason: '$brightness $item',
        );
      }
    }
  });

  test('禁用开关不套用启用态配色', () {
    const disabledSelected = <WidgetState>{
      WidgetState.disabled,
      WidgetState.selected,
    };
    for (final brightness in Brightness.values) {
      final theme = buildKeyCaseTheme(
        brightness: brightness,
        preferences: const AppPreferences(),
      );
      expect(theme.switchTheme.thumbColor?.resolve(disabledSelected), isNull);
      expect(theme.switchTheme.trackColor?.resolve(disabledSelected), isNull);
    }
  });

  test('底部导航选中态跟随主题主色，未选中态使用次级文字令牌', () {
    const selected = <WidgetState>{WidgetState.selected};
    const unselected = <WidgetState>{};
    for (final brightness in Brightness.values) {
      for (var i = 0; i < kcAccentPresets.length; i++) {
        final theme = buildKeyCaseTheme(
          brightness: brightness,
          preferences: AppPreferences(
            colorMode: ThemeColorMode.preset,
            presetIndex: i,
          ),
        );
        final navigation = theme.navigationBarTheme;
        final secondary = theme.colorScheme.onSurface.withValues(alpha: 0.72);
        expect(
          navigation.iconTheme?.resolve(selected)?.color,
          theme.colorScheme.primary,
        );
        expect(
          navigation.labelTextStyle?.resolve(selected)?.color,
          theme.colorScheme.primary,
        );
        expect(
          navigation.indicatorColor,
          theme.colorScheme.primary.withValues(alpha: 0.12),
        );
        expect(navigation.iconTheme?.resolve(unselected)?.color, secondary);
        expect(
          navigation.labelTextStyle?.resolve(unselected)?.color,
          secondary,
        );
      }
    }
    final first = buildKeyCaseTheme(
      brightness: Brightness.light,
      preferences: const AppPreferences(presetIndex: 0),
    );
    final second = buildKeyCaseTheme(
      brightness: Brightness.light,
      preferences: const AppPreferences(presetIndex: 2),
    );
    expect(
      first.navigationBarTheme.iconTheme?.resolve(selected)?.color,
      isNot(second.navigationBarTheme.iconTheme?.resolve(selected)?.color),
    );
  });
}
