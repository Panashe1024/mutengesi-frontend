import 'dart:async';
import 'dart:typed_data';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:camera_windows/camera_windows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_barcode_sdk/dynamsoft_barcode.dart';
import 'package:flutter_barcode_sdk/flutter_barcode_sdk.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/colors.dart';
import '../global.dart';
import '../services/scan_sound_service.dart';
import 'barcode_overlay_painter.dart';

class BarcodeScanner extends StatefulWidget {
  const BarcodeScanner({
    super.key,
    required this.onBarcodeDetected,
    this.onManualEntry,
  });

  final FutureOr<void> Function(String value, String format) onBarcodeDetected;
  final FutureOr<void> Function()? onManualEntry;

  @override
  State<BarcodeScanner> createState() => _BarcodeScannerState();
}

class _BarcodeScannerState extends State<BarcodeScanner>
    with WidgetsBindingObserver {
  static const Duration _scanCooldown = Duration(seconds: 2);
  static const Duration _feedbackDuration = Duration(milliseconds: 950);

  final Map<String, DateTime> _recentDetections = <String, DateTime>{};

  StreamSubscription<CameraErrorEvent>? _errorStreamSubscription;
  StreamSubscription<CameraClosingEvent>? _cameraClosingStreamSubscription;
  StreamSubscription<FrameAvailabledEvent>? _frameAvailableStreamSubscription;
  Timer? _feedbackTimer;

  FlutterBarcodeSdk? _barcodeReader;
  List<CameraDescription> _cameras = <CameraDescription>[];
  List<BarcodeResult> _results = <BarcodeResult>[];

  int _cameraId = -1;
  int _selectedCameraIndex = 0;

  Size? _previewSize;

  bool _isInitializing = true;
  bool _isSwitchingCamera = false;
  bool _isDecodingFrame = false;
  bool _isDispatchingResult = false;

  String? _errorMessage;
  String _statusMessage = 'Preparing the Windows scanner...';
  String? _feedbackMessage;
  String? _latestValue;
  String? _latestFormat;

  bool get _hasPreview => _cameraId >= 0 && _previewSize != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initializeScanner());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _feedbackTimer?.cancel();
    unawaited(_disposeCamera());
    _errorStreamSubscription?.cancel();
    _cameraClosingStreamSubscription?.cancel();
    _frameAvailableStreamSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (_cameraId < 0 && !_isInitializing && !_isDispatchingResult) {
          unawaited(_initializeScanner());
        }
        return;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(_disposeCamera());
        return;
    }
  }

  Future<void> _initializeScanner() async {
    if (!mounted) return;

    setState(() {
      _isInitializing = true;
      _errorMessage = null;
      _statusMessage = 'Preparing the Windows scanner...';
    });

    try {
      _barcodeReader = await BarcodeSdkGlobal.ensureInitialized();
      _windowsCameraPlatform;

      final cameras = await CameraPlatform.instance.availableCameras();
      if (cameras.isEmpty) {
        throw CameraException(
          'NoCamera',
          'No camera was detected on this Windows device.',
        );
      }

      _cameras = cameras;
      if (_selectedCameraIndex >= _cameras.length) {
        _selectedCameraIndex = 0;
      }

      await _startCamera(_selectedCameraIndex);

      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = null;
        _statusMessage =
            'Scanner ready. Hold the barcode in front of the camera.';
      });
    } on BarcodeSdkException catch (error) {
      _setError(error.message);
    } on CameraException catch (error) {
      _setError(_friendlyCameraError(error));
    } catch (error) {
      _setError('Windows scanner could not start.\n$error');
    }
  }

  CameraWindows get _windowsCameraPlatform {
    final platform = CameraPlatform.instance;
    if (platform is! CameraWindows) {
      throw const BarcodeSdkException(
        'The forked `camera_windows` plugin is not active yet.\n'
        'Run `flutter pub get` after updating `pubspec.yaml` so Windows frame '
        'streaming is available.',
      );
    }
    return platform;
  }

  Future<void> _startCamera(int index) async {
    await _disposeCamera(clearResults: true);

    final camera = _cameras[index];
    int cameraId = -1;

    try {
      cameraId = await CameraPlatform.instance.createCamera(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      _errorStreamSubscription?.cancel();
      _errorStreamSubscription = CameraPlatform.instance
          .onCameraError(cameraId)
          .listen(_onCameraError);

      _cameraClosingStreamSubscription?.cancel();
      _cameraClosingStreamSubscription = CameraPlatform.instance
          .onCameraClosing(cameraId)
          .listen(_onCameraClosing);

      _frameAvailableStreamSubscription?.cancel();
      _frameAvailableStreamSubscription = _windowsCameraPlatform
          .onFrameAvailable(cameraId)
          .listen(_onFrameAvailable);

      final initialized = CameraPlatform.instance
          .onCameraInitialized(cameraId)
          .first;

      await CameraPlatform.instance.initializeCamera(cameraId);
      final event = await initialized;

      if (!mounted) {
        await CameraPlatform.instance.dispose(cameraId);
        return;
      }

      setState(() {
        _cameraId = cameraId;
        _selectedCameraIndex = index;
        _previewSize = Size(event.previewWidth, event.previewHeight);
      });
    } on CameraException {
      if (cameraId >= 0) {
        await CameraPlatform.instance.dispose(cameraId);
      }
      rethrow;
    }
  }

  Future<void> _switchCamera(int? index) async {
    if (index == null ||
        index == _selectedCameraIndex ||
        _isSwitchingCamera ||
        index >= _cameras.length) {
      return;
    }

    setState(() {
      _isSwitchingCamera = true;
      _errorMessage = null;
      _statusMessage = 'Switching camera...';
    });

    try {
      await _startCamera(index);
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Scanner ready. Hold the barcode in front of the camera.';
      });
    } on CameraException catch (error) {
      _setError(_friendlyCameraError(error));
    } catch (error) {
      _setError('Could not switch the Windows camera.\n$error');
    } finally {
      if (mounted) {
        setState(() {
          _isSwitchingCamera = false;
        });
      }
    }
  }

  Future<void> _disposeCamera({bool clearResults = false}) async {
    final cameraId = _cameraId;
    _cameraId = -1;
    _previewSize = null;

    await _frameAvailableStreamSubscription?.cancel();
    _frameAvailableStreamSubscription = null;

    await _errorStreamSubscription?.cancel();
    _errorStreamSubscription = null;

    await _cameraClosingStreamSubscription?.cancel();
    _cameraClosingStreamSubscription = null;

    if (cameraId >= 0) {
      try {
        await CameraPlatform.instance.dispose(cameraId);
      } catch (_) {
        // Ignore disposal failures during page transitions.
      }
    }

    if (clearResults && mounted) {
      setState(() {
        _results = <BarcodeResult>[];
      });
    } else {
      _results = <BarcodeResult>[];
    }
  }

  void _onCameraError(CameraErrorEvent event) {
    if (!mounted) return;
    setState(() {
      _errorMessage = 'Camera error: ${event.description}';
      _statusMessage = 'The Windows camera needs attention.';
    });
  }

  void _onCameraClosing(CameraClosingEvent event) {
    if (!mounted) return;
    setState(() {
      _errorMessage =
          'The Windows camera closed unexpectedly. Retry the scanner to continue.';
      _statusMessage = 'Camera connection lost.';
    });
  }

  void _onFrameAvailable(FrameAvailabledEvent event) {
    if (_isDecodingFrame || _isDispatchingResult || _barcodeReader == null) {
      return;
    }

    final json = event.toJson();
    final bytes = _bytesFromEventJson(json);
    if (bytes == null || bytes.isEmpty) {
      return;
    }

    final frameWidth =
        (json['width'] as int?) ?? _previewSize?.width.toInt() ?? 0;
    final frameHeight =
        (json['height'] as int?) ?? _previewSize?.height.toInt() ?? 0;
    final stride = (json['stride'] as int?) ?? frameWidth * 4;

    if (frameWidth <= 0 || frameHeight <= 0 || stride <= 0) {
      return;
    }

    unawaited(_decodeFrame(bytes, frameWidth, frameHeight, stride));
  }

  Uint8List? _bytesFromEventJson(Map<String, dynamic> json) {
    final rawBytes = json['bytes'];
    if (rawBytes is Uint8List) {
      return rawBytes;
    }
    if (rawBytes is List<int>) {
      return Uint8List.fromList(rawBytes);
    }
    return null;
  }

  Future<void> _decodeFrame(
    Uint8List bytes,
    int width,
    int height,
    int stride,
  ) async {
    final barcodeReader = _barcodeReader;
    if (barcodeReader == null) return;

    _isDecodingFrame = true;

    try {
      final results = await barcodeReader.decodeImageBuffer(
        bytes,
        width,
        height,
        stride,
        ImagePixelFormat.IPF_ARGB_8888.index,
        ImageRotation.rotation0.value,
      );

      if (!mounted) return;

      final validResults = results
          .where((result) => result.text.trim().isNotEmpty)
          .toList(growable: false);

      setState(() {
        _previewSize = Size(width.toDouble(), height.toDouble());
        _results = validResults;
        if (validResults.isEmpty) {
          _statusMessage =
              'Scanning continuously. Hold the barcode steady in the frame.';
        } else {
          _latestValue = validResults.first.text.trim();
          _latestFormat = validResults.first.format;
          _statusMessage = 'Barcode detected in the live preview.';
          _errorMessage = null;
        }
      });

      if (validResults.isEmpty) {
        return;
      }

      final primaryResult = validResults.first;
      final value = primaryResult.text.trim();
      if (!_shouldEmit(value)) {
        return;
      }

      await _dispatchBarcode(primaryResult);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Live frame decoding failed.\n$error';
        _statusMessage =
            'The scanner is still running. Adjust the item and retry.';
      });
    } finally {
      _isDecodingFrame = false;
    }
  }

  bool _shouldEmit(String value) {
    final now = DateTime.now();
    _recentDetections.removeWhere(
      (_, lastSeenAt) =>
          now.difference(lastSeenAt) > const Duration(seconds: 8),
    );

    final lastSeenAt = _recentDetections[value];
    if (lastSeenAt != null && now.difference(lastSeenAt) < _scanCooldown) {
      return false;
    }

    _recentDetections[value] = now;
    return true;
  }

  Future<void> _dispatchBarcode(BarcodeResult result) async {
    _isDispatchingResult = true;
    _feedbackTimer?.cancel();

    if (mounted) {
      setState(() {
        _feedbackMessage = '${result.format}: ${result.text.trim()}';
        _latestValue = result.text.trim();
        _latestFormat = result.format;
        _statusMessage = 'Scan successful.';
      });
    }

    try {
      await ScanSoundService.playConfiguredSound();
      await Future<void>.delayed(const Duration(milliseconds: 180));
      await widget.onBarcodeDetected(result.text.trim(), result.format);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'A barcode was detected, but the app could not use it.\n$error';
      });
    } finally {
      _isDispatchingResult = false;
      if (mounted) {
        _feedbackTimer = Timer(_feedbackDuration, () {
          if (!mounted) return;
          setState(() {
            _feedbackMessage = null;
          });
        });
      }
    }
  }

  Future<void> _retryScanner() async {
    await _initializeScanner();
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _statusMessage = 'Scanner needs attention.';
      _isInitializing = false;
    });
  }

  String _friendlyCameraError(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
        return 'Camera permission was denied on Windows. Allow camera access in system settings, then retry.';
      case 'CameraAccessRestricted':
        return 'Camera access is restricted by this Windows device or policy.';
      case 'NoCamera':
        return 'No camera was found on this Windows device.';
      default:
        return 'The Windows camera could not be opened.\n${error.description ?? error.code}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewAccent = _errorMessage != null
        ? Colors.redAccent
        : _feedbackMessage != null
        ? successGreen
        : vibrantOrange;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [veryDarkPurple, Colors.black],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopBar(),
                const SizedBox(height: 20),
                Text(
                  'Windows scan',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'The webcam scans continuously on Windows. Hold the item in front of the camera and the code will be captured automatically.',
                  style: GoogleFonts.inter(
                    color: white80,
                    fontSize: 14.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _feedbackMessage == null
                      ? const SizedBox.shrink()
                      : Container(
                          key: ValueKey<String>(_feedbackMessage!),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: successGreen.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: successGreen.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                color: successGreen,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  _feedbackMessage!,
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final useSidePanel = constraints.maxWidth >= 1020;
                      if (useSidePanel) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 7,
                              child: _buildPreviewPane(previewAccent),
                            ),
                            const SizedBox(width: 20),
                            SizedBox(width: 340, child: _buildInspectorPane()),
                          ],
                        );
                      }

                      return Column(
                        children: [
                          Expanded(
                            flex: 7,
                            child: _buildPreviewPane(previewAccent),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 310,
                            width: double.infinity,
                            child: _buildInspectorPane(),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: () => Navigator.of(context).maybePop(),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const Spacer(),
        if (widget.onManualEntry != null)
          TextButton.icon(
            onPressed: () async => widget.onManualEntry!.call(),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.keyboard_rounded),
            label: const Text('Enter manually'),
          ),
      ],
    );
  }

  Widget _buildPreviewPane(Color accentColor) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: accentColor, width: 2.2),
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.18),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: _buildPreviewContent(accentColor),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                _errorMessage != null
                    ? Icons.warning_amber_rounded
                    : Icons.center_focus_strong_rounded,
                color: _errorMessage != null ? Colors.redAccent : vibrantOrange,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _statusMessage,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewContent(Color accentColor) {
    if (_errorMessage != null && !_hasPreview) {
      return _buildEmptyPreviewState(
        icon: Icons.videocam_off_rounded,
        title: 'Scanner unavailable',
        subtitle: _errorMessage!,
      );
    }

    if (!_hasPreview) {
      return _buildEmptyPreviewState(
        icon: Icons.camera_alt_rounded,
        title: 'Opening camera',
        subtitle: 'Preparing the live webcam preview for continuous scanning.',
        busy: true,
      );
    }

    final previewSize = _previewSize!;
    return Center(
      child: AspectRatio(
        aspectRatio: previewSize.width / previewSize.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPlatform.instance.buildPreview(_cameraId),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: BarcodeOverlayPainter(
                    results: _results,
                    sourceSize: previewSize,
                    accentColor: accentColor,
                  ),
                ),
              ),
            ),
            Positioned.fill(child: _buildGuideFrame()),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyPreviewState({
    required IconData icon,
    required String title,
    required String subtitle,
    bool busy = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 34,
                height: 34,
                child: CircularProgressIndicator(
                  strokeWidth: 2.8,
                  valueColor: AlwaysStoppedAnimation<Color>(vibrantOrange),
                ),
              )
            else
              Icon(icon, size: 40, color: vibrantOrange),
            const SizedBox(height: 18),
            Text(
              title,
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: white80, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideFrame() {
    return IgnorePointer(
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.72,
          heightFactor: 0.46,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.9),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(
                  'Place the code inside this area',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInspectorPane() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Scanner settings',
            style: GoogleFonts.poppins(
              color: veryDarkPurple,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The Windows scanner runs continuously and debounces repeat reads for 2 seconds per code.',
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.68),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          if (_cameras.length > 1) ...[
            Text(
              'Camera device',
              style: GoogleFonts.inter(
                color: veryDarkPurple,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              initialValue: _selectedCameraIndex,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                filled: true,
                fillColor: const Color(0xFFF7F6FB),
              ),
              items: List<DropdownMenuItem<int>>.generate(
                _cameras.length,
                (index) => DropdownMenuItem<int>(
                  value: index,
                  child: Text(
                    _cameras[index].name,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              onChanged: _isInitializing || _isSwitchingCamera
                  ? null
                  : _switchCamera,
            ),
            const SizedBox(height: 18),
          ],
          _buildStatusTile(
            label: 'Live status',
            value: _errorMessage ?? _statusMessage,
            accentColor: _errorMessage != null
                ? Colors.redAccent
                : successGreen,
          ),
          const SizedBox(height: 12),
          _buildStatusTile(
            label: 'Latest result',
            value: _latestValue == null
                ? 'No barcode emitted yet.'
                : '${_latestFormat ?? 'Barcode'}: $_latestValue',
            accentColor: vibrantOrange,
          ),
          const SizedBox(height: 12),
          _buildStatusTile(
            label: 'Formats enabled',
            value:
                'EAN-13, EAN-8, UPC-A, UPC-E, Code 128, Code 39, QR Code, Data Matrix, and all other formats supported by Dynamsoft.',
            accentColor: deepPurple,
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isInitializing || _isSwitchingCamera
                  ? null
                  : _retryScanner,
              style: ElevatedButton.styleFrom(
                backgroundColor: deepPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              icon: _isInitializing || _isSwitchingCamera
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
              label: Text(
                _isInitializing || _isSwitchingCamera
                    ? 'Working...'
                    : 'Retry scanner',
              ),
            ),
          ),
          if (widget.onManualEntry != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async => widget.onManualEntry!.call(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: deepPurple,
                  side: BorderSide(color: deepPurple.withValues(alpha: 0.22)),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                icon: const Icon(Icons.keyboard_rounded),
                label: const Text('Enter code manually'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusTile({
    required String label,
    required String value,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F6FB),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(top: 5),
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
