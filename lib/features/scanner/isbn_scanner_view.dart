import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../domain/isbn.dart';

enum IsbnScannerFailureKind {
  cameraPermissionDenied,
  cameraUnavailable,
  unexpected,
}

enum IsbnScannerTorchState { unavailable, off, on }

class IsbnScannerCode {
  const IsbnScannerCode({required this.text, required this.isEan13});

  final String text;
  final bool isEan13;
}

class IsbnScannerViewState {
  const IsbnScannerViewState.ready({
    this.torch = IsbnScannerTorchState.unavailable,
  }) : failureKind = null,
       cause = null;

  const IsbnScannerViewState.failed({
    required IsbnScannerFailureKind kind,
    required this.cause,
  }) : failureKind = kind,
       torch = IsbnScannerTorchState.unavailable;

  final IsbnScannerFailureKind? failureKind;
  final Object? cause;
  final IsbnScannerTorchState torch;

  IsbnScannerFailureKind get kind => failureKind!;
}

abstract interface class IsbnScannerDriver {
  Stream<IsbnScannerCode> get codes;
  ValueListenable<IsbnScannerViewState> get state;
  Widget buildCameraPreview(BuildContext context);
  Future<void> toggleTorch();
  Future<void> retryCamera();
  Future<void> openSettings();
  void dispose();
}

class IsbnScannerView extends StatefulWidget {
  const IsbnScannerView({
    required this.codes,
    required this.state,
    required this.preview,
    required this.onToggleTorch,
    required this.onRetryCamera,
    required this.onOpenSettings,
    super.key,
  });

  final Stream<IsbnScannerCode> codes;
  final ValueListenable<IsbnScannerViewState> state;
  final Widget preview;
  final Future<void> Function() onToggleTorch;
  final Future<void> Function() onRetryCamera;
  final Future<void> Function() onOpenSettings;

  @override
  State<IsbnScannerView> createState() => _IsbnScannerViewState();
}

class _IsbnScannerViewState extends State<IsbnScannerView> {
  static const _invalidCodeCooldown = Duration(seconds: 3);
  static const _invalidCodeSnackBarDuration = Duration(seconds: 2);
  static const _invalidCodeSnackBarMargin = EdgeInsets.fromLTRB(16, 0, 16, 88);

  StreamSubscription<IsbnScannerCode>? _subscription;
  final Map<String, Timer> _invalidCodeCooldowns = {};
  bool _finished = false;
  Object? _actionError;

  @override
  void initState() {
    super.initState();
    _subscribe(widget.codes);
  }

  @override
  void didUpdateWidget(covariant IsbnScannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.codes != widget.codes) {
      _subscription?.cancel();
      _subscribe(widget.codes);
    }
  }

  void _subscribe(Stream<IsbnScannerCode> codes) {
    _subscription = codes.listen(
      _onCode,
      onError: (Object error) {
        if (mounted) {
          setState(() => _actionError = error);
        }
      },
    );
  }

  void _onCode(IsbnScannerCode code) {
    if (_finished || !mounted) {
      return;
    }
    final isbn = code.isEan13 ? normalizeScannedIsbn13(code.text) : null;
    if (isbn == null) {
      _showInvalidCode(code.text);
      return;
    }
    _finished = true;
    Navigator.of(context).pop(isbn);
  }

  void _showInvalidCode(String code) {
    if (_invalidCodeCooldowns.containsKey(code)) {
      return;
    }

    _invalidCodeCooldowns[code] = Timer(_invalidCodeCooldown, () {
      _invalidCodeCooldowns.remove(code);
    });

    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            Strings.scannerInvalidCode,
            key: ValueKey('isbn-scanner-invalid-code'),
          ),
          duration: _invalidCodeSnackBarDuration,
          behavior: SnackBarBehavior.floating,
          margin: _invalidCodeSnackBarMargin,
        ),
      );
    unawaited(HapticFeedback.lightImpact());
  }

  Future<void> _runAction(Future<void> Function() action) async {
    setState(() => _actionError = null);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(() => _actionError = error);
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    for (final timer in _invalidCodeCooldowns.values) {
      timer.cancel();
    }
    _invalidCodeCooldowns.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(Strings.scannerTitle),
        leading: IconButton(
          key: const ValueKey('isbn-scanner-close'),
          tooltip: Strings.scannerClose,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ),
      body: ValueListenableBuilder<IsbnScannerViewState>(
        valueListenable: widget.state,
        builder: (context, state, _) {
          final actionError = _actionError;
          if (actionError != null) {
            return _UnexpectedScannerError(
              cause: actionError,
              onManual: _closeManually,
            );
          }
          if (state.failureKind != null) {
            return _ScannerFailureView(
              state: state,
              onRetry: () => _runAction(widget.onRetryCamera),
              onOpenSettings: () => _runAction(widget.onOpenSettings),
              onManual: _closeManually,
            );
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              widget.preview,
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                Strings.scannerInstruction,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                Strings.scannerPrivacy,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (state.torch != IsbnScannerTorchState.unavailable)
                            IconButton.filledTonal(
                              key: const ValueKey('isbn-scanner-torch'),
                              tooltip: state.torch == IsbnScannerTorchState.on
                                  ? Strings.scannerTorchOff
                                  : Strings.scannerTorchOn,
                              onPressed: () => _runAction(widget.onToggleTorch),
                              icon: Icon(
                                state.torch == IsbnScannerTorchState.on
                                    ? Icons.flashlight_on
                                    : Icons.flashlight_off,
                              ),
                            )
                          else
                            const SizedBox(width: 48),
                          FilledButton(
                            key: const ValueKey('isbn-scanner-manual'),
                            onPressed: _closeManually,
                            child: const Text(Strings.scannerManual),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _closeManually() => Navigator.of(context).pop();
}

class _ScannerFailureView extends StatelessWidget {
  const _ScannerFailureView({
    required this.state,
    required this.onRetry,
    required this.onOpenSettings,
    required this.onManual,
  });

  final IsbnScannerViewState state;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    final permissionDenied =
        state.kind == IsbnScannerFailureKind.cameraPermissionDenied;
    final cameraUnavailable =
        state.kind == IsbnScannerFailureKind.cameraUnavailable;
    if (!permissionDenied && !cameraUnavailable) {
      return _UnexpectedScannerError(cause: state.cause, onManual: onManual);
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              cameraUnavailable
                  ? Strings.scannerCameraUnavailable
                  : Strings.scannerCameraDenied,
              textAlign: TextAlign.center,
            ),
            if (permissionDenied) ...[
              const SizedBox(height: 8),
              const Text(
                Strings.scannerCameraSettings,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                key: const ValueKey('isbn-scanner-retry'),
                onPressed: onRetry,
                child: const Text(Strings.scannerRetryPermission),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const ValueKey('isbn-scanner-open-settings'),
                onPressed: onOpenSettings,
                child: const Text(Strings.scannerOpenSettings),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('isbn-scanner-manual'),
              onPressed: onManual,
              child: const Text(Strings.scannerManual),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnexpectedScannerError extends StatelessWidget {
  const _UnexpectedScannerError({required this.cause, required this.onManual});

  final Object? cause;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              Strings.scannerUnexpectedError,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ExpansionTile(
              title: const Text(Strings.scannerTechnicalDetails),
              children: [
                SelectableText(
                  cause?.toString() ?? Strings.scannerUnknownError,
                ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onManual,
              child: const Text(Strings.scannerManual),
            ),
          ],
        ),
      ),
    );
  }
}
