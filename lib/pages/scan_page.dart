import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../app/app_theme.dart';
import '../app/haptics.dart';
import '../app/import/google_migration.dart';
import '../app/import/otpauth_parser.dart';
import '../app/keycase_controller.dart';
import '../app/keycase_scope.dart';
import '../app/logging/app_logger.dart';
import '../app/messages.dart';
import '../app/models/models.dart';
import '../l10n/app_localizations.dart';
import 'editor_page.dart';

/// 扫码添加令牌。
///
/// 只接受 `otpauth://` 与 Google 迁移二维码：其他内容不做自动处理。
/// 普通令牌识别后进入新建编辑页，用户确认保存后才写入保险库。
class TokenScanPage extends StatefulWidget {
  const TokenScanPage({super.key, this.initialLink});

  /// 测试/预填入口；非空时不启动相机，直接走链接解析流程。
  final String? initialLink;

  @override
  State<TokenScanPage> createState() => _TokenScanPageState();
}

class _TokenScanPageState extends State<TokenScanPage>
    with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    autoStart: false,
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
  );
  KeyCaseController? _keyCase;
  bool _handling = false;
  bool _cameraRequested = false;
  String? _error;

  bool get _hasInitialLink => (widget.initialLink ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final link = widget.initialLink;
    if (link != null && link.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _consume(link));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = KeyCaseScope.read(context);
    if (!identical(controller, _keyCase)) {
      _keyCase?.removeListener(_syncCamera);
      _keyCase = controller;
      controller.addListener(_syncCamera);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncCamera());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keyCase?.removeListener(_syncCamera);
    _controller.dispose();
    super.dispose();
  }

  bool _shouldRunCamera() {
    if (!mounted || _hasInitialLink) return false;
    final controller = _keyCase;
    if (controller == null || !controller.state.isUnlocked) return false;
    if (ModalRoute.of(context)?.isCurrent != true) return false;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  void _syncCamera() {
    if (!mounted) return;
    final shouldRun = _shouldRunCamera();
    if (shouldRun == _cameraRequested) return;
    _cameraRequested = shouldRun;
    if (shouldRun) {
      unawaited(_startCamera());
    } else {
      unawaited(_stopCamera());
    }
  }

  Future<void> _startCamera() async {
    try {
      await _controller.start();
    } catch (error) {
      AppLogger.warn(
        'start camera failed '
        '(${error is MobileScannerException ? error.errorCode.name : error.runtimeType})',
      );
    }
  }

  Future<void> _stopCamera() async {
    try {
      await _controller.stop();
    } catch (error) {
      AppLogger.warn(
        'stop camera failed '
        '(${error is MobileScannerException ? error.errorCode.name : error.runtimeType})',
      );
    }
  }

  void _retryCamera() {
    if (!mounted || !_shouldRunCamera()) return;
    setState(() => _error = null);
    _cameraRequested = true;
    unawaited(_startCamera());
  }

  Future<void> _openSettings() async {
    await _keyCase?.openAppSettings();
  }

  Future<void> _consume(String raw) async {
    if (_handling || !mounted) return;
    final controller = _keyCase ?? KeyCaseScope.read(context);
    if (!controller.state.isUnlocked) return;
    _handling = true;
    try {
      // Google Authenticator 的迁移二维码是另一种协议，直接整体导入。
      if (isGoogleMigrationLink(raw)) {
        final ok = await controller.importGoogleMigrationLink(raw);
        if (!mounted) return;
        if (!ok) {
          final error = controller.lastOperationError;
          setState(() {
            _error = error == null
                ? AppLocalizations.of(context).errorMigrationInvalid
                : errorText(AppLocalizations.of(context), error);
            _handling = false;
          });
          return;
        }
        if (controller.state.isUnlocked &&
            ModalRoute.of(context)?.isCurrent == true) {
          KcHaptics.light(context);
          Navigator.of(context).pop(true);
        } else {
          _handling = false;
        }
        return;
      }

      final payload = parseOtpauthUri(raw);
      if (!mounted) return;
      if (payload == null) {
        setState(() {
          _error = AppLocalizations.of(context).editorSecretInvalid;
          _handling = false;
        });
        return;
      }
      // 扫码只负责识别：把结果当作草稿打开新建令牌页，用户点保存才写入。
      if (!controller.state.isUnlocked ||
          ModalRoute.of(context)?.isCurrent != true) {
        _handling = false;
        return;
      }
      final item = payload.toItem(DateTime.now().toUtc());
      KcHaptics.light(context);
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              ItemEditorPage(kind: ItemKind.totp, initialDraft: item),
        ),
      );
    } catch (error) {
      AppLogger.warn('scan consume failed (${error.runtimeType})');
      if (mounted) {
        setState(() {
          _error = AppLocalizations.of(context).editorSecretInvalid;
          _handling = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: kcCanvasDark,
      appBar: AppBar(
        title: Text(l10n.editorScanQr),
        backgroundColor: kcCanvasDark,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: <Widget>[
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                final raw = barcode.rawValue;
                if (raw != null && raw.isNotEmpty) {
                  unawaited(_consume(raw));
                  break;
                }
              }
            },
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      l10n.scanCameraUnavailable,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: _retryCamera,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(l10n.actionRetry),
                        ),
                        TextButton(
                          onPressed: _openSettings,
                          child: Text(l10n.scanOpenSettings),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const _ScannerFrame(),
          if (_error != null)
            Positioned(
              left: 24,
              right: 24,
              bottom: 48,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: kcSemantic(context, kcDanger),
                  borderRadius: BorderRadius.circular(kcRadiusMd),
                ),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScannerFrame extends StatelessWidget {
  const _ScannerFrame();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 240,
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kcRadiusXl),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.7),
            width: 2,
          ),
        ),
      ),
    );
  }
}
