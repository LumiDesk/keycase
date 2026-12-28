import 'dart:math' as math;

import 'package:anchored_menu/anchored_menu.dart';
import 'package:flutter/material.dart';
import 'package:solid_dialog/solid_dialog.dart';

import 'app_typography.dart';
import 'models/models.dart';

// 画布与内容基色：一律不透明实色，不做玻璃/模糊/渐变。
const Color kcCanvasLight = Color(0xFFF3F5F8);
const Color kcCanvasDark = Color(0xFF101318);
const Color kcSurfaceLight = Color(0xFFFFFFFF);
const Color kcCardSurfaceDark = Color(0xFF1A1F27);
const Color kcSurfaceRaisedDark = Color(0xFF232A35);
const Color kcInk = Color(0xFF151922);
const Color kcLine = Color(0xFFE1E8F1);

/// KeyCase 的主色：信任蓝。
const Color kcAccent = Color(0xFF2563EB);
const Color kcDanger = Color(0xFFE84D6A);
const Color kcWarning = Color(0xFFFFB33E);
const Color kcSuccess = Color(0xFF12B8A6);

/// 浅色底语义色变体：亮色在白底对比度不足 AA，统一压暗后再用。
const Color kcDangerOnLight = Color(0xFFC2334F);
const Color kcWarningOnLight = Color(0xFF8A5A00);
const Color kcSuccessOnLight = Color(0xFF0B7A6C);

/// 全彩图标底板：深色主题下纯黑字形靠它保证可见，因此两套主题共用同一浅色。
const Color kcIconPlate = Color(0xFFF6F8FB);

const double kcCardRadius = 16;
const double kcRadiusSm = 8;
const double kcRadiusMd = 12;
const double kcRadiusLg = 16;
const double kcRadiusXl = 24;
const double kcRadiusPill = 32;
const double kcHeaderHeight = 56;
const double kcPageMaxWidth = 440;

/// 预设主色板。索引与 [AppPreferences.presetIndex] 对应。
const List<Color> kcAccentPresets = <Color>[
  kcAccent,
  Color(0xFF0E8C8C),
  Color(0xFF1F9D55),
  Color(0xFFD97706),
  Color(0xFFDB2777),
];

/// 首字母头像的固定色板；文字前景由相对亮度自动选择。
const List<Color> kcAvatarColors = <Color>[
  Color(0xFF2563EB),
  Color(0xFF0E8C8C),
  Color(0xFF7C3AED),
  Color(0xFFD97706),
  Color(0xFFDB2777),
  Color(0xFF1F9D55),
];

Color kcContentSurfaceColor(Brightness brightness) =>
    brightness == Brightness.dark ? kcCardSurfaceDark : kcSurfaceLight;

Color kcElevatedSurfaceColor(Brightness brightness) =>
    brightness == Brightness.dark ? kcSurfaceRaisedDark : kcSurfaceLight;

/// 语义色在当前明暗下的实际取值。
Color kcSemantic(BuildContext context, Color color) =>
    kcSemanticFor(Theme.of(context).brightness, color);

Color kcSemanticFor(Brightness brightness, Color color) {
  if (brightness == Brightness.dark) return color;
  return switch (color) {
    kcDanger => kcDangerOnLight,
    kcWarning => kcWarningOnLight,
    kcSuccess => kcSuccessOnLight,
    _ => color,
  };
}

/// 由用户偏好解析出主色。
Color kcPrimaryFor(AppPreferences preferences, Brightness brightness) {
  return switch (preferences.colorMode) {
    ThemeColorMode.system =>
      brightness == Brightness.dark ? const Color(0xFF8AB4F8) : kcAccent,
    ThemeColorMode.preset =>
      kcAccentPresets[preferences.presetIndex.clamp(
        0,
        kcAccentPresets.length - 1,
      )],
    ThemeColorMode.custom => Color(preferences.customColorValue),
  };
}

double _relativeLuminance(Color color) {
  double channel(double value) {
    return value <= 0.03928
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

/// WCAG 对比度（1–21）。
double kcContrastRatio(Color foreground, Color background) {
  final first = _relativeLuminance(foreground);
  final second = _relativeLuminance(background);
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

/// 在黑/白中选对比度更高的一方，避免 Material 的亮度阈值在边界色上误判。
Color kcOnColor(Color background) {
  const black = Color(0xFF000000);
  const white = Color(0xFFFFFFFF);
  return kcContrastRatio(black, background) >=
          kcContrastRatio(white, background)
      ? black
      : white;
}

/// 把主色沿 HSL 明度轴调整到与背景至少 [minContrast] 的对比度。
Color kcEnsureContrast(
  Color color,
  Color background, {
  double minContrast = 4.5,
}) {
  if (kcContrastRatio(color, background) >= minContrast) return color;
  final hsl = HSLColor.fromColor(color);
  final darken = _relativeLuminance(background) > 0.5;
  for (var step = 1; step <= 100; step++) {
    final lightness = (hsl.lightness + (darken ? -step : step) / 100).clamp(
      0.0,
      1.0,
    );
    final candidate = HSLColor.fromAHSL(
      color.a,
      hsl.hue,
      hsl.saturation,
      lightness,
    ).toColor();
    if (kcContrastRatio(candidate, background) >= minContrast) {
      return candidate;
    }
  }
  return darken ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
}

/// 页面副标题等次级文字，保证浅色/深色下都满足正文对比度。
Color kcSecondaryTextColor(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72);

/// 输入提示、辅助说明等更轻的文字；仍保持可读对比度。
Color kcMutedTextColor(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62);

ThemeData buildKeyCaseTheme({
  required Brightness brightness,
  required AppPreferences preferences,
}) {
  final isDark = brightness == Brightness.dark;
  final useSystemColors = preferences.colorMode == ThemeColorMode.system;
  final requestedPrimary = kcPrimaryFor(preferences, brightness);
  final primary = useSystemColors
      ? requestedPrimary
      : kcEnsureContrast(
          requestedPrimary,
          isDark ? kcCardSurfaceDark : kcSurfaceLight,
        );
  final seedScheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: brightness,
    primary: useSystemColors ? null : primary,
    onPrimary: useSystemColors ? null : kcOnColor(primary),
  );
  final canvas = isDark ? kcCanvasDark : kcCanvasLight;
  final colorScheme = seedScheme.copyWith(
    surface: canvas,
    onSurface: isDark ? const Color(0xFFF0F3F8) : kcInk,
  );
  // 开关开启时始终使用白色圆点。主色在深色模式下可能被提亮到需要黑色前景，
  // 但那个前景只适合文字/图标；开关圆点若跟着变黑，在卡片上会非常突兀。
  // 如果主色本身太亮，无法与白色圆点保持 3:1 对比，就只把开关轨道压暗。
  const switchThumb = Color(0xFFFFFFFF);
  final switchTrack = kcEnsureContrast(
    seedScheme.primary,
    switchThumb,
    minContrast: 3,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: canvas,
    useSystemColors: useSystemColors,
    visualDensity: VisualDensity.compact,
    splashFactory: InkSparkle.splashFactory,
    dividerTheme: DividerThemeData(
      color: isDark ? Colors.white10 : kcLine,
      thickness: 0.8,
      space: 1,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(40, 40),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: seedScheme.primary,
        foregroundColor: seedScheme.onPrimary,
        minimumSize: const Size(44, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kcRadiusMd),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(48, 44),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: seedScheme.primary,
      foregroundColor: seedScheme.onPrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kcRadiusLg),
      ),
    ),
    switchTheme: SwitchThemeData(
      // 禁用态交给 Material 默认配色，避免不可操作的开关看起来仍处于启用态。
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.selected) ? switchThumb : null;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.selected) ? switchTrack : null;
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? kcCardSurfaceDark : kcSurfaceLight,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kcRadiusMd),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kcRadiusMd),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kcRadiusMd),
        borderSide: BorderSide(color: seedScheme.primary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kcRadiusMd),
        borderSide: BorderSide(color: kcSemanticFor(brightness, kcDanger)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kcRadiusMd),
        borderSide: BorderSide(
          color: kcSemanticFor(brightness, kcDanger),
          width: 1.4,
        ),
      ),
    ),
  );

  final textTheme = base.textTheme.copyWith(
    headlineMedium: base.textTheme.headlineMedium?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w800,
      height: 1.2,
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 17, height: 1.25),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontSize: 15,
      height: 1.25,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: base.textTheme.titleSmall?.copyWith(fontSize: 13, height: 1.25),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 14, height: 1.4),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 13, height: 1.4),
    bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 12, height: 1.35),
    labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 12, height: 1.25),
    labelMedium: base.textTheme.labelMedium?.copyWith(
      fontSize: 11,
      height: 1.25,
    ),
    labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 10, height: 1.2),
  );

  return base.copyWith(
    textTheme: textTheme,
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: colorScheme.primary.withValues(alpha: 0.12),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        return IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? colorScheme.primary
              : colorScheme.onSurface.withValues(alpha: 0.72),
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return kcFontWeightStyle(
          selected ? FontWeight.w600 : FontWeight.w500,
          base: textTheme.labelMedium?.copyWith(
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurface.withValues(alpha: 0.72),
          ),
        );
      }),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return colorScheme.primary.withValues(alpha: 0.10);
        }
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)) {
          return colorScheme.primary.withValues(alpha: 0.06);
        }
        return null;
      }),
    ),
    extensions: <ThemeExtension<dynamic>>[
      AnchoredMenuThemeData(
        surfaceColor: kcElevatedSurfaceColor(brightness),
        borderColor: isDark ? Colors.white.withValues(alpha: 0.12) : kcLine,
        foregroundColor: colorScheme.onSurface,
        selectedColor: colorScheme.primary,
        panelBorderRadius: BorderRadius.circular(kcRadiusXl),
        itemBorderRadius: BorderRadius.circular(kcRadiusLg),
        minWidth: 168,
      ),
      SolidDialogThemeData(
        surfaceColor: kcElevatedSurfaceColor(brightness),
        borderColor: isDark ? Colors.white.withValues(alpha: 0.12) : kcLine,
        infoColor: colorScheme.primary,
        warningColor: kcSemanticFor(brightness, kcWarning),
        dangerColor: kcSemanticFor(brightness, kcDanger),
        inputFillColor: isDark ? kcCanvasDark : kcCanvasLight,
        inputBorderColor: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : kcLine,
        barrierColor: Colors.black.withValues(alpha: 0.42),
        titleStyle: kcFontWeightStyle(
          FontWeight.w800,
          base: textTheme.titleMedium?.copyWith(fontSize: 18, height: 1.25),
        ),
        messageStyle: textTheme.bodyMedium?.copyWith(
          height: 1.5,
          color: colorScheme.onSurface.withValues(alpha: 0.72),
        ),
        actionTextStyle: kcFontWeightStyle(
          FontWeight.w700,
          base: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
        panelBorderRadius: BorderRadius.circular(kcRadiusXl),
        actionBorderRadius: BorderRadius.circular(kcRadiusMd),
        inputBorderRadius: BorderRadius.circular(kcRadiusMd),
        maxWidth: 360,
        maxHeightFactor: 0.82,
      ),
    ],
  );
}
