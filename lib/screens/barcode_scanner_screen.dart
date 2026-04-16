import 'dart:async';
import 'package:camera/camera.dart' hide ImageFormat;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_barcode_sdk/dynamsoft_barcode.dart';
import 'package:flutter_barcode_sdk/flutter_barcode_sdk.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/colors.dart';
import '../services/scan_sound_service.dart';
import '../widgets/barcode_scanner.dart' as windows_scanner;

const String barcodeManualEntryResult = '__barcode_manual_entry__';

const String _barcodeSdkLicenseKey = String.fromEnvironment(
  'DYNAMSOFT_BARCODE_LICENSE',
  defaultValue:
      'DLS2eyJoYW5kc2hha2VDb2RlIjoiMjAwMDAxLTE2NDk4Mjk3OTI2MzUiLCJvcmdhbml6YXRpb25JRCI6IjIwMDAwMSIsInNlc3Npb25QYXNzd29yZCI6IndTcGR6Vm05WDJrcEQ5YUoifQ==',
);

enum _BarcodeScannerMode {
  androidDynamsoft,
  androidFallback,
  windows,
  unsupported,
}

bool _preferOfflineAndroidScanner = false;

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  FlutterBarcodeSdk? _barcodeReader;
  CameraController? _cameraController;
  CameraController? _fallbackCameraController;
  _BarcodeScannerMode _mode = _BarcodeScannerMode.unsupported;

  bool _isInitializing = true;
  bool _canProcessFrame = true;
  bool _isClosing = false;
  bool _isTorchAvailable = false;
  bool _isTorchEnabled = false;

  String? _errorMessage;
  String? _statusMessage;
  String? _lastSeenCode;

  bool get _isAndroidMode =>
      _mode == _BarcodeScannerMode.androidDynamsoft ||
      _mode == _BarcodeScannerMode.androidFallback;

  CameraController? get _activeCameraController =>
      _mode == _BarcodeScannerMode.androidFallback
      ? _fallbackCameraController
      : _cameraController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_initializeForPlatform());
    });
  }

  @override
  void dispose() {
    unawaited(_stopCamera());
    super.dispose();
  }

  void _log(String message) {
    debugPrint('[BarcodeScanner] $message');
  }

  void _logError(String context, Object error, [StackTrace? stackTrace]) {
    debugPrint('[BarcodeScanner] $context: $error');
    if (stackTrace != null) {
      debugPrintStack(
        label: '[BarcodeScanner] $context stack trace',
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _initializeForPlatform() async {
    if (kIsWeb) {
      _setUnsupported(
        'Barcode scanning is not available in the web build. Type the barcode manually.',
      );
      return;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        await _initializeAndroidScanner();
        return;
      case TargetPlatform.windows:
        _prepareWindowsMode();
        return;
      default:
        _setUnsupported(
          'Barcode scanning is only available on Android and Windows in this app.',
        );
    }
  }

  Future<void> _initializeAndroidScanner() async {
    if (mounted) {
      setState(() {
        _mode = _BarcodeScannerMode.androidDynamsoft;
        _isInitializing = true;
        _canProcessFrame = true;
        _errorMessage = null;
        _statusMessage = null;
        _lastSeenCode = null;
        _isTorchAvailable = false;
        _isTorchEnabled = false;
      });
    }

    if (_preferOfflineAndroidScanner) {
      await _switchToAndroidFallbackScanner(
        'Scanner ready. Point the back camera at the barcode.',
      );
      return;
    }

    try {
      _log('Initializing Android barcode reader and camera.');
      await _initializeBarcodeReader();
      await _initializeCamera();
      if (!mounted || _mode != _BarcodeScannerMode.androidDynamsoft) return;
      setState(() {
        _isInitializing = false;
        _statusMessage = 'Point the back camera at a barcode.';
      });
    } on _BarcodeScannerInitializationException catch (error, stackTrace) {
      _logError('Android scanner initialization failed', error, stackTrace);
      if (error.isSdkIssue) {
        _preferOfflineAndroidScanner = true;
        await _switchToAndroidFallbackScanner(
          'Scanner ready. Point the back camera at the barcode.',
        );
        return;
      }
      _setError(error.message);
    } on CameraException catch (error) {
      _logError('Camera initialization failed', error);
      _setError(_readableCameraError(error));
    } catch (error, stackTrace) {
      _logError('Scanner initialization failed', error, stackTrace);
      _setError(
        'Barcode scanner could not start on this Android device.\n$error',
      );
    }
  }

  Future<void> _initializeBarcodeReader() async {
    _barcodeReader ??= FlutterBarcodeSdk();

    final licenseResult = await _barcodeReader!.setLicense(
      _barcodeSdkLicenseKey,
    );
    if (licenseResult != 0) {
      throw _BarcodeScannerInitializationException(
        'Barcode license activation failed with code $licenseResult.',
        isSdkIssue: true,
        isLicenseIssue: true,
      );
    }

    final initResult = await _barcodeReader!.init();
    if (initResult != 0) {
      throw _BarcodeScannerInitializationException(
        'Reader initialization failed with code $initResult.',
        isSdkIssue: true,
      );
    }

    try {
      final formatsResult = await _barcodeReader!.setBarcodeFormats(
        BarcodeFormat.ONED,
      );
      if (formatsResult != 0) {
        _log(
          'Barcode format setup returned code $formatsResult. Continuing with SDK defaults.',
        );
      }
    } on PlatformException catch (error, stackTrace) {
      _logError(
        'Barcode format setup failed; continuing with SDK defaults',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw CameraException(
        'NoCamera',
        'No camera was detected on this device.',
      );
    }

    final selectedCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    _log(
      'Using camera: ${selectedCamera.name} (${selectedCamera.lensDirection.name}).',
    );

    final controller = CameraController(
      selectedCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );

    await controller.initialize();
    await _syncTorchAvailability(controller);
    await controller.startImageStream(_processCameraImage);

    if (!mounted) {
      await controller.dispose();
      return;
    }

    setState(() {
      _cameraController = controller;
    });
  }

  Future<void> _switchToAndroidFallbackScanner(String message) async {
    await _stopCamera();
    if (!mounted) return;

    setState(() {
      _mode = _BarcodeScannerMode.androidFallback;
      _isInitializing = false;
      _canProcessFrame = true;
      _errorMessage = null;
      _statusMessage = message;
      _lastSeenCode = null;
      _isTorchAvailable = false;
      _isTorchEnabled = false;
    });
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isClosing || !_canProcessFrame || _barcodeReader == null) {
      return;
    }

    if (image.planes.isEmpty) {
      return;
    }

    final plane = image.planes.first;
    if (plane.bytes.isEmpty) {
      return;
    }

    _canProcessFrame = false;

    try {
      final isAndroidNv21 =
          defaultTargetPlatform == TargetPlatform.android &&
          image.format.group == ImageFormatGroup.nv21 &&
          image.planes.length == 1;

      final results = await _barcodeReader!.decodeImageBuffer(
        plane.bytes,
        image.width,
        image.height,
        plane.bytesPerRow,
        isAndroidNv21
            ? ImagePixelFormat.IPF_NV21.index
            : ImagePixelFormat.IPF_GRAYSCALED.index,
        _rotationForCurrentOrientation(),
      );

      if (!mounted || _isClosing || results.isEmpty) {
        return;
      }

      final barcodeText = results
          .map((result) => result.text.trim())
          .firstWhere((text) => text.isNotEmpty, orElse: () => '');

      if (barcodeText.isEmpty) {
        return;
      }

      _log('Detected barcode: $barcodeText');
      setState(() {
        _lastSeenCode = barcodeText;
      });

      await _finishWithCode(barcodeText);
    } catch (error, stackTrace) {
      _logError('Frame decode failed', error, stackTrace);
    } finally {
      _canProcessFrame = true;
    }
  }

  int _rotationForCurrentOrientation() {
    if (!mounted) {
      return ImageRotation.rotation0.value;
    }

    final orientation = MediaQuery.of(context).orientation;
    if (defaultTargetPlatform == TargetPlatform.android &&
        orientation == Orientation.portrait) {
      return ImageRotation.rotation90.value;
    }

    return ImageRotation.rotation0.value;
  }

  void _prepareWindowsMode() {
    if (!mounted) return;
    setState(() {
      _mode = _BarcodeScannerMode.windows;
      _isInitializing = false;
      _canProcessFrame = true;
      _errorMessage = null;
      _statusMessage = null;
      _lastSeenCode = null;
      _isTorchAvailable = false;
      _isTorchEnabled = false;
    });
  }

  Future<void> _toggleTorch() async {
    final controller = _activeCameraController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final targetMode = _isTorchEnabled ? FlashMode.off : FlashMode.torch;
    try {
      await controller.setFlashMode(targetMode);
      if (!mounted) return;
      setState(() {
        _isTorchAvailable = true;
        _isTorchEnabled = targetMode == FlashMode.torch;
      });
    } on CameraException catch (error, stackTrace) {
      _logError('Flashlight toggle failed', error, stackTrace);
      if (!mounted) return;
      setState(() {
        _isTorchAvailable = false;
        _isTorchEnabled = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Flashlight is not available on this camera.'),
        ),
      );
    }
  }

  Future<void> _syncTorchAvailability(CameraController controller) async {
    try {
      await controller.setFlashMode(FlashMode.off);
      if (!mounted) return;
      setState(() {
        _isTorchAvailable = true;
        _isTorchEnabled = false;
      });
    } on CameraException catch (error, stackTrace) {
      _logError('Flashlight is unavailable', error, stackTrace);
      if (!mounted) return;
      setState(() {
        _isTorchAvailable = false;
        _isTorchEnabled = false;
      });
    }
  }

  void _handleFallbackControllerCreated(
    CameraController? controller,
    Exception? error,
  ) {
    _fallbackCameraController = controller;
    if (controller == null) {
      if (error != null) {
        _logError('Backup scanner controller failed', error);
      }
      if (!mounted) return;
      setState(() {
        _isTorchAvailable = false;
        _isTorchEnabled = false;
      });
      return;
    }

    unawaited(_syncTorchAvailability(controller));
  }

  void _handleFallbackScan(Code result) {
    final barcodeText = result.text?.trim() ?? '';
    if (barcodeText.isEmpty) {
      return;
    }

    setState(() {
      _lastSeenCode = barcodeText;
    });
    unawaited(_finishWithCode(barcodeText));
  }

  Future<void> _finishWithCode(String code, {bool playSound = true}) async {
    if (_isClosing) return;
    _isClosing = true;
    if (playSound) {
      unawaited(ScanSoundService.playConfiguredSound());
    }
    await _stopCamera();
    _fallbackCameraController = null;
    if (!mounted) return;
    Navigator.of(context).pop(code);
  }

  Future<void> _finishWithManualEntry() async {
    if (_isClosing) return;
    _isClosing = true;
    await _stopCamera();
    _fallbackCameraController = null;
    if (!mounted) return;
    Navigator.of(context).pop(barcodeManualEntryResult);
  }

  Future<void> _retryScanner() async {
    await _stopCamera();
    _fallbackCameraController = null;
    if (!mounted) return;

    _isClosing = false;
    switch (_mode) {
      case _BarcodeScannerMode.androidDynamsoft:
      case _BarcodeScannerMode.androidFallback:
        await _initializeAndroidScanner();
        return;
      case _BarcodeScannerMode.windows:
        _prepareWindowsMode();
        return;
      case _BarcodeScannerMode.unsupported:
        return;
    }
  }

  Future<void> _stopCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    final fallbackController = _fallbackCameraController;
    _fallbackCameraController = null;

    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (error, stackTrace) {
        _logError('Stopping camera stream failed', error, stackTrace);
      }

      try {
        await controller.dispose();
      } catch (error, stackTrace) {
        _logError('Disposing camera failed', error, stackTrace);
      }
    }

    if (fallbackController != null &&
        !identical(fallbackController, controller)) {
      try {
        if (fallbackController.value.isStreamingImages) {
          await fallbackController.stopImageStream();
        }
      } catch (error, stackTrace) {
        _logError('Stopping fallback camera stream failed', error, stackTrace);
      }

      try {
        await fallbackController.dispose();
      } catch (error, stackTrace) {
        _logError('Disposing fallback camera failed', error, stackTrace);
      }
    }
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _isInitializing = false;
    });
  }

  void _setUnsupported(String message) {
    if (!mounted) return;
    setState(() {
      _mode = _BarcodeScannerMode.unsupported;
      _errorMessage = message;
      _isInitializing = false;
      _statusMessage = null;
    });
  }

  String _readableCameraError(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
        return 'Camera access was denied. Allow camera permission, then try scanning again.';
      case 'CameraAccessRestricted':
        return 'Camera access is restricted on this device.';
      default:
        return 'The camera could not be opened.\n${error.description ?? error.code}';
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_mode) {
      case _BarcodeScannerMode.windows:
        return windows_scanner.BarcodeScanner(
          onBarcodeDetected: (value, format) =>
              _finishWithCode(value, playSound: false),
          onManualEntry: _finishWithManualEntry,
        );
      case _BarcodeScannerMode.androidFallback:
        return _buildMobileScannerShell(
          preview: _buildFallbackPreview(),
          description:
              'Point the back camera at a barcode. As soon as it is recognized, we will fill in the code for you.',
          loadingLabel: 'Starting the backup scanner...',
          idleLabel: 'Scanning for a barcode...',
        );
      case _BarcodeScannerMode.androidDynamsoft:
      case _BarcodeScannerMode.unsupported:
        return _buildMobileScannerShell(
          preview: _buildAndroidPreview(),
          description:
              'Point the back camera at a barcode. As soon as it is recognized, we will fill in the code for you.',
          loadingLabel: 'Starting the Android scanner...',
          idleLabel: 'Scanning for a barcode...',
        );
    }
  }

  Widget _buildMobileScannerShell({
    required Widget preview,
    required String description,
    required String loadingLabel,
    required String idleLabel,
  }) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            preview,
            Positioned.fill(child: _buildScreenShade()),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTopActions(
                    showTorch: _isAndroidMode && _isTorchAvailable,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Scan barcode',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: GoogleFonts.inter(color: white80, height: 1.45),
                  ),
                  const Spacer(),
                  Center(child: _buildScanFrame()),
                  const Spacer(),
                  _buildMobileBottomCard(
                    loadingLabel: loadingLabel,
                    idleLabel: idleLabel,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAndroidPreview() {
    final controller = _cameraController;
    final hasPreview = controller != null && controller.value.isInitialized;

    if (hasPreview) {
      return CameraPreview(controller);
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [veryDarkPurple, Colors.black],
        ),
      ),
    );
  }

  Widget _buildFallbackPreview() {
    return ReaderWidget(
      key: const ValueKey('android-barcode-backup-scanner'),
      onScan: _handleFallbackScan,
      onControllerCreated: _handleFallbackControllerCreated,
      codeFormat: Format.linearCodes,
      tryHarder: true,
      tryRotate: true,
      tryDownscale: true,
      scanDelay: const Duration(milliseconds: 250),
      scanDelaySuccess: const Duration(milliseconds: 900),
      showScannerOverlay: false,
      showFlashlight: false,
      showToggleCamera: false,
      showGallery: false,
      cropPercent: 0.58,
      resolution: ResolutionPreset.high,
      loading: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [veryDarkPurple, Colors.black],
          ),
        ),
      ),
    );
  }

  Widget _buildTopActions({required bool showTorch}) {
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: () => Navigator.of(context).pop(),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const Spacer(),
        if (showTorch) ...[
          IconButton.filledTonal(
            onPressed: _toggleTorch,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              foregroundColor: _isTorchEnabled ? vibrantOrange : Colors.white,
            ),
            icon: Icon(
              _isTorchEnabled
                  ? Icons.flashlight_on_rounded
                  : Icons.flashlight_off_rounded,
            ),
            tooltip: _isTorchEnabled
                ? 'Turn flashlight off'
                : 'Turn flashlight on',
          ),
          const SizedBox(width: 8),
        ],
        TextButton.icon(
          onPressed: _finishWithManualEntry,
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          icon: const Icon(Icons.keyboard_rounded),
          label: const Text('Enter manually'),
        ),
      ],
    );
  }

  Widget _buildScanFrame() {
    return Container(
      width: 260,
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: vibrantOrange, width: 3),
        boxShadow: [
          BoxShadow(
            color: vibrantOrange.withValues(alpha: 0.22),
            blurRadius: 28,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 18,
            top: 18,
            child: _cornerMarker(top: true, left: true),
          ),
          Positioned(
            right: 18,
            top: 18,
            child: _cornerMarker(top: true, left: false),
          ),
          Positioned(
            left: 18,
            bottom: 18,
            child: _cornerMarker(top: false, left: true),
          ),
          Positioned(
            right: 18,
            bottom: 18,
            child: _cornerMarker(top: false, left: false),
          ),
        ],
      ),
    );
  }

  Widget _buildScreenShade() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.45),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.55),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBottomCard({
    required String loadingLabel,
    required String idleLabel,
  }) {
    if (_errorMessage != null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: vibrantOrange),
                const SizedBox(width: 10),
                Text(
                  'Scanner needs attention',
                  style: GoogleFonts.poppins(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage!,
              style: GoogleFonts.inter(
                color: veryDarkPurple.withValues(alpha: 0.74),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _retryScanner,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: deepPurple,
                      side: BorderSide(
                        color: deepPurple.withValues(alpha: 0.22),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _finishWithManualEntry,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: deepPurple,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.keyboard_rounded),
                    label: const Text('Type code'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final message = _lastSeenCode != null
        ? 'Detected: $_lastSeenCode'
        : _statusMessage == null
        ? idleLabel
        : '${_statusMessage!}\n$idleLabel';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: _isInitializing
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      valueColor: AlwaysStoppedAnimation<Color>(vibrantOrange),
                    ),
                  )
                : _lastSeenCode != null
                ? Container(
                    width: 12,
                    height: 12,
                    decoration: const BoxDecoration(
                      color: successGreen,
                      shape: BoxShape.circle,
                    ),
                  )
                : const Icon(
                    Icons.info_outline_rounded,
                    color: vibrantOrange,
                    size: 22,
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              _isInitializing ? loadingLabel : message,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cornerMarker({required bool top, required bool left}) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        border: Border(
          top: top
              ? const BorderSide(color: Colors.white, width: 4)
              : BorderSide.none,
          left: left
              ? const BorderSide(color: Colors.white, width: 4)
              : BorderSide.none,
          right: !left
              ? const BorderSide(color: Colors.white, width: 4)
              : BorderSide.none,
          bottom: !top
              ? const BorderSide(color: Colors.white, width: 4)
              : BorderSide.none,
        ),
        borderRadius: BorderRadius.only(
          topLeft: top && left ? const Radius.circular(12) : Radius.zero,
          topRight: top && !left ? const Radius.circular(12) : Radius.zero,
          bottomLeft: !top && left ? const Radius.circular(12) : Radius.zero,
          bottomRight: !top && !left ? const Radius.circular(12) : Radius.zero,
        ),
      ),
    );
  }
}

class _BarcodeScannerInitializationException implements Exception {
  const _BarcodeScannerInitializationException(
    this.message, {
    this.isSdkIssue = false,
    this.isLicenseIssue = false,
  });

  final String message;
  final bool isSdkIssue;
  final bool isLicenseIssue;

  @override
  String toString() => message;
}
