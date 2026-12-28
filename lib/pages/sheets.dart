import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solid_dialog/solid_dialog.dart';

import '../app/app_theme.dart';
import '../app/feedback.dart';
import '../app/haptics.dart';
import '../app/keycase_scope.dart';
import '../l10n/app_localizations.dart';

Timer? _clipboardClearTimer;
int _clipboardCopyGeneration = 0;

/// 关闭剪贴板自动清除或发生新的复制时，取消旧计时器。
void cancelPendingClipboardClear() {
  _clipboardCopyGeneration++;
  _clipboardClearTimer?.cancel();
  _clipboardClearTimer = null;
}

/// 弹层统一入口。
///
/// 页面不得裸写 `showModalBottomSheet`：圆角、拖拽把手、安全区与最大高度必须
/// 一致，否则不同页面会出现三套观感。
Future<T?> showKcSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: kcElevatedSurfaceColor(theme.brightness),
    showDragHandle: true,
    useSafeArea: true,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(kcRadiusXl)),
    ),
    constraints: const BoxConstraints(maxWidth: kcPageMaxWidth),
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: builder(sheetContext),
      );
    },
  );
}

/// 阻塞加载框的本地化封装；任务完成或抛错后按路由身份关闭。
Future<T> runWithKcLoadingDialog<T>({
  required BuildContext context,
  required String message,
  required Future<T> Function() task,
}) {
  return runWithSolidLoadingDialog<T>(
    context: context,
    message: message,
    task: task,
  );
}

/// 可取消的阻塞进度框；取消只触发 [onCancel]，任务自行收尾后对话框关闭。
Future<T> runWithKcProgressDialog<T>({
  required BuildContext context,
  required String title,
  required ValueListenable<SolidDialogProgress?> progress,
  required Future<T> Function() task,
  VoidCallback? onCancel,
}) {
  return runWithSolidProgressDialog<T>(
    context: context,
    title: title,
    progress: progress,
    task: task,
    onCancel: onCancel,
    cancelLabel: AppLocalizations.of(context).actionCancel,
  );
}

/// 信息对话框：与确认框共用表面色、圆角和按钮位置。
Future<void> showKcInfo({
  required BuildContext context,
  required String title,
  required String message,
  String? closeLabel,
}) async {
  final l10n = AppLocalizations.of(context);
  await showSolidInfoDialog(
    context: context,
    title: title,
    message: message,
    closeLabel: closeLabel ?? l10n.actionClose,
  );
}

/// 二次确认。破坏性操作传 `destructive: true`，按钮会变成警示色。
Future<bool> showKcConfirm({
  required BuildContext context,
  required String title,
  required String message,
  String? confirmLabel,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final result = await showSolidDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final dialog = SolidDialog(
        title: title,
        message: message,
        icon: destructive ? Icons.warning_amber_rounded : null,
        tone: destructive ? SolidDialogTone.danger : SolidDialogTone.neutral,
        actions: <SolidDialogAction>[
          SolidDialogAction(
            label: l10n.actionCancel,
            onPressed: (context) => Navigator.of(context).pop(false),
          ),
          SolidDialogAction(
            label: confirmLabel ?? l10n.actionDelete,
            kind: destructive
                ? SolidDialogActionKind.destructive
                : SolidDialogActionKind.primary,
            onPressed: (context) {
              if (destructive) {
                KcHaptics.medium(context);
              } else {
                KcHaptics.light(context);
              }
              Navigator.of(context).pop(true);
            },
          ),
        ],
      );
      if (!destructive) return dialog;
      // SolidDialog 的破坏性按钮使用 danger 填充，但包内不单独推导前景色；
      // 局部覆盖以免亮主色的 onPrimary 被错误地带到危险按钮上。
      final theme = Theme.of(dialogContext);
      final danger = kcSemantic(dialogContext, kcDanger);
      return Theme(
        data: theme.copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(foregroundColor: kcOnColor(danger)),
          ),
        ),
        child: dialog,
      );
    },
  );
  return result ?? false;
}

/// 通用文本输入。取消、遮罩或返回时返回 null；保存时返回原始输入，不自动 trim。
Future<String?> showKcTextInput({
  required BuildContext context,
  required String title,
  String? initialValue,
  String? hint,
  int maxLines = 1,
  bool obscure = false,
  TextInputType? keyboardType,
}) {
  return showSolidDialog<String>(
    context: context,
    builder: (_) {
      return _TextInputDialog(
        title: title,
        initialValue: initialValue,
        hint: hint,
        maxLines: maxLines,
        obscure: obscure,
        keyboardType: keyboardType,
      );
    },
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    this.initialValue,
    this.hint,
    this.maxLines = 1,
    this.obscure = false,
    this.keyboardType,
  });

  final String title;
  final String? initialValue;
  final String? hint;
  final int maxLines;
  final bool obscure;
  final TextInputType? keyboardType;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final singleLine = widget.obscure || widget.maxLines == 1;
    return SolidDialog(
      title: widget.title,
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: widget.obscure,
        enableSuggestions: !widget.obscure,
        autocorrect: !widget.obscure,
        maxLines: widget.obscure ? 1 : widget.maxLines,
        keyboardType: widget.keyboardType,
        textInputAction: singleLine
            ? TextInputAction.done
            : TextInputAction.newline,
        onSubmitted: singleLine
            ? (_) => Navigator.of(context).pop(_controller.text)
            : null,
        decoration: InputDecoration(
          hintText: widget.hint,
          labelText: widget.hint == null || widget.hint!.isEmpty
              ? null
              : (singleLine && !widget.obscure ? null : widget.hint),
        ),
      ),
      actions: <SolidDialogAction>[
        SolidDialogAction(
          label: l10n.actionCancel,
          onPressed: (context) => Navigator.of(context).pop(),
        ),
        SolidDialogAction(
          label: l10n.actionSave,
          kind: SolidDialogActionKind.primary,
          onPressed: (context) => Navigator.of(context).pop(_controller.text),
        ),
      ],
    );
  }
}

/// 复制到剪贴板并给出轻反馈。全应用统一走这里。
///
/// 默认 60 秒后清除，但只在剪贴板仍然是自己写入的内容时清除，
/// 避免覆盖用户后来复制的其他内容。
Future<void> copyToClipboard(
  BuildContext context,
  String value, {
  bool feedback = true,
  Duration clearAfter = const Duration(seconds: 60),
}) async {
  final autoClear =
      KeyCaseScope.maybeRead(context)?.preferences.clipboardAutoClear ?? true;
  await Clipboard.setData(ClipboardData(text: value));
  if (autoClear && value.isNotEmpty && clearAfter > Duration.zero) {
    final generation = ++_clipboardCopyGeneration;
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = Timer(clearAfter, () {
      unawaited(_clearClipboardIfCurrent(value, generation));
    });
  } else {
    cancelPendingClipboardClear();
  }
  if (!context.mounted || !feedback) return;
  KcHaptics.light(context);
  final messenger = KcFeedbackScope.maybeOf(context);
  messenger?.show(AppLocalizations.of(context).copied);
}

Future<void> _clearClipboardIfCurrent(String value, int generation) async {
  if (generation != _clipboardCopyGeneration) return;
  try {
    final current = await Clipboard.getData(Clipboard.kTextPlain);
    if (generation == _clipboardCopyGeneration && current?.text == value) {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
  } catch (_) {
    // 后台读取剪贴板可能被系统拒绝；此时宁可不覆盖，也不误清用户内容。
  } finally {
    if (generation == _clipboardCopyGeneration) {
      _clipboardClearTimer = null;
    }
  }
}
