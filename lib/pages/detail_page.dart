import '../app/keycase_controller.dart';

import 'dart:async';

import 'package:anchored_menu/anchored_menu.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_theme.dart';
import '../app/app_typography.dart';
import '../app/feedback.dart';
import '../app/haptics.dart';
import '../app/keycase_scope.dart';
import '../app/logging/app_logger.dart';
import '../app/models/models.dart';
import '../app/otp/otp.dart';
import '../app/security/security_audit.dart';
import '../app/util/date_format.dart';
import '../app/util/url_tools.dart';
import '../common_widgets.dart';
import '../l10n/app_localizations.dart';
import 'editor_page.dart';
import 'sheets.dart';

/// 条目详情：登录项显示字段，令牌显示大码磁贴。
class ItemDetailPage extends StatefulWidget {
  const ItemDetailPage({super.key, required this.itemId});

  final String itemId;

  @override
  State<ItemDetailPage> createState() => _ItemDetailPageState();
}

class _ItemDetailPageState extends State<ItemDetailPage> {
  bool _showPassword = false;

  /// 手动揭开验证码的截止时间；到点后自动恢复隐藏。
  DateTime? _revealUntil;
  Timer? _revealTimer;
  KeyCaseController? _controller;
  int? _sessionGeneration;
  String? _tokenSignature;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = KeyCaseScope.read(context);
    if (!identical(controller, _controller)) {
      _controller?.removeListener(_onControllerChanged);
      _controller = controller;
      controller.addListener(_onControllerChanged);
    }
    _sessionGeneration = controller.sessionGeneration;
    _tokenSignature = _signatureOf(
      controller.state.data?.itemById(widget.itemId),
    );
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerChanged);
    _revealTimer?.cancel();
    super.dispose();
  }

  void _onControllerChanged() {
    final controller = _controller;
    if (controller == null) return;
    final generation = controller.sessionGeneration;
    final item = controller.state.data?.itemById(widget.itemId);
    final signature = _signatureOf(item);
    final sessionChanged = generation != _sessionGeneration;
    final tokenChanged = signature != _tokenSignature;
    _sessionGeneration = generation;
    _tokenSignature = signature;
    if (!sessionChanged && !tokenChanged) return;
    _revealTimer?.cancel();
    _revealTimer = null;
    _revealUntil = null;
    if (sessionChanged) _showPassword = false;
    if (mounted) setState(() {});
  }

  void _openEditor(VaultItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItemEditorPage(kind: item.kind, itemId: item.id),
      ),
    );
  }

  Future<void> _confirmDelete(VaultItem item) async {
    final l10n = AppLocalizations.of(context);
    final controller = KeyCaseScope.read(context);
    final confirmed = await showKcConfirm(
      context: context,
      title: l10n.detailDelete,
      message: l10n.detailDeleteMessage,
      confirmLabel: l10n.detailDelete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final deleted = await controller.deleteItem(item.id);
    if (!mounted || !deleted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    if (route.isCurrent && controller.state.isUnlocked) {
      navigator.pop(true);
    } else {
      navigator.removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = KeyCaseScope.of(context);
    final l10n = AppLocalizations.of(context);
    final item = controller.state.data?.itemById(widget.itemId);
    if (item == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final preferences = controller.preferences;

    return Scaffold(
      body: SafeArea(
        child: KcPage(
          child: Column(
            children: <Widget>[
              KcSubHeader(
                title: item.isToken ? l10n.navTokens : l10n.navLogins,
                onBack: () => Navigator.of(context).maybePop(),
                actions: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('detail_favorite'),
                    tooltip: item.favorite
                        ? l10n.detailUnfavorite
                        : l10n.detailFavorite,
                    onPressed: () {
                      KcHaptics.selection(context);
                      controller.toggleFavorite(item.id);
                    },
                    icon: Icon(
                      item.favorite
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: item.favorite
                          ? kcSemantic(context, kcWarning)
                          : null,
                    ),
                  ),
                  AnchoredMenuButton(
                    icon: Icons.more_vert_rounded,
                    tooltip: l10n.actionMore,
                    entries: <AnchoredMenuEntry>[
                      AnchoredMenuItem(
                        id: 'edit',
                        title: l10n.actionEdit,
                        icon: Icons.edit_outlined,
                        onPressed: () {
                          KcHaptics.selection(context);
                          _openEditor(item);
                        },
                      ),
                      const AnchoredMenuDivider(),
                      AnchoredMenuItem(
                        id: 'delete',
                        title: l10n.detailDelete,
                        icon: Icons.delete_outline_rounded,
                        foregroundColor: kcSemantic(context, kcDanger),
                        onPressed: () {
                          KcHaptics.selection(context);
                          _confirmDelete(item);
                        },
                      ),
                    ],
                  ),
                ],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(top: 4, bottom: 32),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: _DetailHero(item: item),
                    ),
                    const SizedBox(height: 14),
                    if (item.isToken)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: TapRegion(
                          onTapOutside: (_) => _hideCode(),
                          child: _TokenPanel(
                            item: item,
                            showCode: preferences.showTokenCodes,
                            showNext: preferences.showNextToken,
                            grouping: preferences.codeGrouping,
                            codeEffect: kcCodeEffectOf(
                              preferences.codeAnimation,
                            ),
                            revealedUntil: _revealUntil,
                            onReveal: _revealFor,
                          ),
                        ),
                      )
                    else
                      _LoginPanel(
                        item: item,
                        showPassword: _showPassword,
                        onTogglePassword: () {
                          KcHaptics.selection(context);
                          setState(() => _showPassword = !_showPassword);
                        },
                      ),
                    if (item.notes.trim().isNotEmpty)
                      KcTextSection(title: l10n.detailNotes, text: item.notes),
                    if (item.isToken) ...<Widget>[
                      KcSectionLabel(l10n.editorAdvanced),
                      _detailCard(<Widget>[
                        KcDetailRow(
                          label: l10n.detailTokenType,
                          value: _typeLabel(item.totp!.type, l10n),
                        ),
                        KcDetailRow(
                          label: l10n.detailTokenAlgorithm,
                          value: item.totp!.algorithm.name.toUpperCase(),
                        ),
                        KcDetailRow(
                          label: l10n.detailTokenDigits,
                          value: '${item.totp!.effectiveDigits}',
                        ),
                        KcDetailRow(
                          label: l10n.detailTokenPeriod,
                          value: l10n.secondsValue(item.totp!.period),
                        ),
                        if (item.totp!.isCounterBased)
                          KcDetailRow(
                            label: l10n.detailTokenCounter,
                            value: '${item.totp!.counter}',
                          ),
                      ]),
                    ],
                    KcSectionLabel(l10n.detailUpdated),
                    _detailCard(<Widget>[
                      KcDetailRow(
                        label: l10n.detailCreated,
                        value: formatDateTime(context, item.createdAt),
                      ),
                      KcDetailRow(
                        label: l10n.detailUpdated,
                        value: formatDateTime(context, item.updatedAt),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _revealFor() {
    setState(() {
      _revealUntil = DateTime.now().add(const Duration(seconds: 10));
    });
    _revealTimer?.cancel();
    _revealTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _revealUntil = null);
    });
  }

  void _hideCode() {
    _revealTimer?.cancel();
    _revealTimer = null;
    if (_revealUntil == null) return;
    setState(() => _revealUntil = null);
  }
}

String _typeLabel(OtpType type, AppLocalizations l10n) => switch (type) {
  OtpType.totp => l10n.tokenTypeTotp,
  OtpType.hotp => l10n.tokenTypeHotp,
  OtpType.steam => l10n.tokenTypeSteam,
};

/// 详情卡片：行内左右留白由 [KcDetailRow] 提供，行间统一使用分割线。
Widget _detailCard(List<Widget> rows) {
  if (rows.isEmpty) return const SizedBox.shrink();
  return KcCard(
    margin: const EdgeInsets.symmetric(horizontal: 12),
    padding: EdgeInsets.zero,
    child: Column(
      children: <Widget>[
        for (var i = 0; i < rows.length; i++) ...<Widget>[
          if (i > 0) const KcRowDivider(),
          rows[i],
        ],
      ],
    ),
  );
}

class _DetailHero extends StatelessWidget {
  const _DetailHero({required this.item});

  final VaultItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        KcItemIcon(item: item, size: 56),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                item.displayTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall,
              ),
              if (item.username.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    item.username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: kcSecondaryTextColor(context),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LoginPanel extends StatelessWidget {
  const _LoginPanel({
    required this.item,
    required this.showPassword,
    required this.onTogglePassword,
  });

  final VaultItem item;
  final bool showPassword;
  final VoidCallback onTogglePassword;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = <Widget>[
      if (item.username.trim().isNotEmpty)
        KcDetailRow(
          label: l10n.detailUsername,
          value: item.username,
          onCopy: () => copyToClipboard(context, item.username),
        ),
      if (item.password.trim().isNotEmpty)
        KcDetailRow(
          label: l10n.detailPassword,
          value: item.password,
          obscure: !showPassword,
          onCopy: () => copyToClipboard(context, item.password),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                onPressed: onTogglePassword,
                tooltip: showPassword
                    ? l10n.actionHidePassword
                    : l10n.actionShowPassword,
                icon: Icon(
                  showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
              ),
              if (isWeakPassword(item.password))
                Tooltip(
                  message: l10n.securityWeak,
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: kcSemantic(context, kcWarning),
                  ),
                ),
            ],
          ),
        ),
      for (final url in item.urls)
        if (displayUrl(url).trim().isNotEmpty)
          KcDetailRow(
            label: l10n.detailUrl,
            value: displayUrl(url),
            onCopy: () => copyToClipboard(context, url),
            onTap: () => _openUrl(context, url),
          ),
    ];
    return _detailCard(rows);
  }

  Future<void> _openUrl(BuildContext context, String raw) async {
    final normalized = normalizeUrl(raw);
    if (normalized == null) return;
    try {
      final launched = await launchUrl(
        Uri.parse(normalized),
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        KcFeedbackScope.maybeOf(context)
            ?.show(AppLocalizations.of(context).errorOpenLinkFailed);
      }
    } catch (error) {
      AppLogger.warn('open url failed (${error.runtimeType})');
      if (context.mounted) {
        KcFeedbackScope.maybeOf(context)
            ?.show(AppLocalizations.of(context).errorOpenLinkFailed);
      }
    }
  }
}

String? _signatureOf(VaultItem? item) {
  final secret = item?.totp;
  if (secret == null) return null;
  return '${secret.type.name}|${secret.secret}|${secret.algorithm.name}|'
      '${secret.digits}|${secret.period}|${secret.counter}';
}

class _TokenPanel extends StatelessWidget {
  const _TokenPanel({
    required this.item,
    required this.showCode,
    required this.showNext,
    required this.grouping,
    required this.codeEffect,
    required this.revealedUntil,
    required this.onReveal,
  });

  final VaultItem item;
  final bool showCode;
  final bool showNext;
  final CodeGrouping grouping;
  final KcCodeEffect codeEffect;
  final DateTime? revealedUntil;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    final secret = item.totp;
    if (secret == null) return const SizedBox.shrink();
    final controller = KeyCaseScope.of(context);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return ValueListenableBuilder<int>(
      valueListenable: controller.clock.seconds,
      builder: (context, seconds, _) {
        final time = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
        final revealed =
            revealedUntil != null && DateTime.now().isBefore(revealedUntil!);
        final visible = showCode || revealed;
        final counter = otpCounterAt(secret, time);
        final code = generateOtpCode(secret: secret, counter: counter);
        final remaining = otpSecondsRemaining(secret, time);
        final formatted = formatOtpCode(
          code,
          grouping,
          steam: secret.type == OtpType.steam,
        );
        final next = secret.isCounterBased ? null : nextOtpCode(secret, time);
        final nextFormatted = next == null
            ? null
            : formatOtpCode(
                next,
                grouping,
                steam: secret.type == OtpType.steam,
              );

        return Column(
          children: <Widget>[
            Material(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(kcRadiusLg),
              child: InkWell(
                borderRadius: BorderRadius.circular(kcRadiusLg),
                onTap: () {
                  if (!visible) onReveal();
                  unawaited(copyToClipboard(context, code));
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            KcAnimatedCode(
                              text: formatted,
                              effect: codeEffect,
                              obscured: !visible,
                              style: kcFontWeightStyle(
                                FontWeight.w700,
                                base: theme.textTheme.headlineMedium?.copyWith(
                                  fontSize: 30,
                                  fontFamily: kcCodeFontFamily,
                                  letterSpacing: 6,
                                  color: visible
                                      ? theme.colorScheme.onSurface
                                      : kcMutedTextColor(context),
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            if (showNext && nextFormatted != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                // 隐藏态保留圆点占位，和主验证码一致。
                                child: KcAnimatedCode(
                                  text: nextFormatted,
                                  effect: codeEffect,
                                  fadeOnly: true,
                                  obscured: !visible,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: kcMutedTextColor(context),
                                    fontFamily: kcCodeFontFamily,
                                    letterSpacing: 2.4,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 6),
                            Text(
                              visible ? l10n.actionCopy : l10n.detailShowCode,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: kcMutedTextColor(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (secret.isCounterBased)
                        IconButton.filledTonal(
                          onPressed: () {
                            KcHaptics.light(context);
                            controller.advanceHotp(item.id);
                          },
                          icon: const Icon(Icons.skip_next_rounded),
                          tooltip: l10n.actionNext,
                        )
                      else
                        KcCountdownRing(
                          remaining: remaining,
                          period: secret.period,
                          size: 44,
                          stroke: 4,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (secret.isCounterBased)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4, right: 4),
                child: Row(
                  children: <Widget>[
                    Text(
                      '${l10n.detailTokenCounter}: ${secret.counter}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: kcMutedTextColor(context),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        KcHaptics.light(context);
                        controller.advanceHotp(item.id);
                      },
                      icon: const Icon(Icons.skip_next_rounded, size: 18),
                      label: Text(l10n.actionNext),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
