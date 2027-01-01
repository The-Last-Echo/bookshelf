import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/services.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import 'isbn_scanner_view.dart';

abstract interface class IsbnScanner {
  Future<String?> scan(BuildContext context);
}

final isbnScannerProvider = Provider<IsbnScanner>(
  (ref) => const ZxingIsbnScanner(),
);

final isbnScannerDriverProvider = Provider.autoDispose<IsbnScannerDriver>((
  ref,
) {
  final driver = ZxingIsbnScannerDriver();
  ref.onDispose(driver.dispose);
  return driver;
});

class ZxingIsbnScanner implements IsbnScanner {
  const ZxingIsbnScanner();

  @override
  Future<String?> scan(BuildContext context) => Navigator.of(context)
      .push<String?>(
        MaterialPageRoute<String?>(builder: (_) => const IsbnScannerScreen()),
      );
}

class IsbnScannerScreen extends ConsumerWidget {
  const IsbnScannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driver = ref.watch(isbnScannerDriverProvider);
    return IsbnScannerView(
      codes: driver.codes,
      state: driver.state,
      preview: driver.buildCameraPreview(context),
      onToggleTorch: driver.toggleTorch,
      onRetryCamera: driver.retryCamera,
      onOpenSettings: driver.openSettings,
    );
  }
}

class ZxingIsbnScannerDriver implements IsbnScannerDriver {
  ZxingIsbnScannerDriver()
    : _controller = ScannerController(
        formats: const {
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.upcA,
          BarcodeFormat.qrCode,
        },
        maxBarcodes: 1,
        detection: DetectionMode.distinct,
      ) {
    _controller.addListener(_updateState);
    _updateState();
  }

  static const _settingsChannel = MethodChannel('bookshelf/app_settings');
  final ScannerController _controller;
  final ValueNotifier<IsbnScannerViewState> _state = ValueNotifier(
    const IsbnScannerViewState.ready(),
  );

  @override
  Stream<IsbnScannerCode> get codes => _controller.barcodes.expand(
    (capture) => capture.barcodes.map(
      (barcode) => IsbnScannerCode(
        text: barcode.text,
        isEan13: barcode.format == BarcodeFormat.ean13,
      ),
    ),
  );

  @override
  ValueListenable<IsbnScannerViewState> get state => _state;

  @override
  Widget buildCameraPreview(BuildContext context) => BarcodeScanner(
    controller: _controller,
    theme: ScannerTheme(accent: Theme.of(context).colorScheme.primary),
  );

  void _updateState() {
    final scannerState = _controller.value;
    final error = scannerState.error;
    if (scannerState.status == ScannerStatus.error) {
      if (error == null) {
        _state.value = IsbnScannerViewState.failed(
          kind: IsbnScannerFailureKind.unexpected,
          cause: StateError(Strings.scannerMissingErrorCause),
        );
        return;
      }
      final kind = switch (error) {
        CameraPermissionException() =>
          IsbnScannerFailureKind.cameraPermissionDenied,
        CameraNotFoundException() => IsbnScannerFailureKind.cameraUnavailable,
        _ => IsbnScannerFailureKind.unexpected,
      };
      _state.value = IsbnScannerViewState.failed(kind: kind, cause: error);
      return;
    }

    _state.value = IsbnScannerViewState.ready(
      torch: switch (scannerState.torch) {
        TorchState.unavailable => IsbnScannerTorchState.unavailable,
        TorchState.off => IsbnScannerTorchState.off,
        TorchState.on => IsbnScannerTorchState.on,
      },
    );
  }

  @override
  Future<void> toggleTorch() => _controller.toggleTorch();

  @override
  Future<void> retryCamera() => _controller.start();

  @override
  Future<void> openSettings() =>
      _settingsChannel.invokeMethod<void>('openAppSettings');

  @override
  void dispose() {
    _controller.removeListener(_updateState);
    _controller.dispose();
    _state.dispose();
  }
}
