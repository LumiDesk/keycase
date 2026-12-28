import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'keycase_scope.dart';

/// 应用触感反馈的统一入口。
///
/// 三档强度：
/// - [selection]：底部导航、菜单、开关、收藏等选择动作；
/// - [light]：复制、保存成功、扫码识别等完成动作；
/// - [medium]：破坏性操作确认等需要重量感的动作。
///
/// 每次触发都读取当前设备的触感偏好；关闭后不发送任何平台调用。
abstract final class KcHaptics {
  static bool enabled(BuildContext context) {
    return KeyCaseScope.maybeRead(context)?.preferences.hapticFeedback ?? true;
  }

  static void selection(BuildContext context) {
    _play(context, HapticFeedback.selectionClick);
  }

  static void light(BuildContext context) {
    _play(context, HapticFeedback.lightImpact);
  }

  static void medium(BuildContext context) {
    _play(context, HapticFeedback.mediumImpact);
  }

  static void _play(BuildContext context, Future<void> Function() feedback) {
    if (!enabled(context)) return;
    // 设备没有触感马达、系统关闭触感或平台通道不可用时静默降级，
    // 触感只做增强反馈，不能影响业务动作。
    unawaited(feedback().catchError((Object _) {}));
  }
}
