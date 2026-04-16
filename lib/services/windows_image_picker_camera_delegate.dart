import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import '../constants/colors.dart';

class WindowsImagePickerCameraDelegate extends ImagePickerCameraDelegate {
  WindowsImagePickerCameraDelegate(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Future<XFile?> takePhoto({
    ImagePickerCameraDelegateOptions options =
        const ImagePickerCameraDelegateOptions(),
  }) async {
    final context = navigatorKey.currentContext;
    if (context == null) return null;

    return Navigator.of(context).push<XFile>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _WindowsCameraCapturePage(options: options),
      ),
    );
  }

  @override
  Future<XFile?> takeVideo({
    ImagePickerCameraDelegateOptions options =
        const ImagePickerCameraDelegateOptions(),
  }) async {
    return null;
  }
}

class _WindowsCameraCapturePage extends StatefulWidget {
  const _WindowsCameraCapturePage({required this.options});

  final ImagePickerCameraDelegateOptions options;

  @override
  State<_WindowsCameraCapturePage> createState() =>
      _WindowsCameraCapturePageState();
}

class _WindowsCameraCapturePageState extends State<_WindowsCameraCapturePage> {
  CameraController? _controller;
  bool _loading = true;
  bool _capturing = false;
  String? _error;
  String? _resolutionUsed;

  void _log(String message) {
    debugPrint('[WindowsCameraDelegate] $message');
  }

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      _log('Initializing Windows camera page...');
      final cameras = await availableCameras();
      _log('availableCameras returned ${cameras.length} device(s).');
      for (final camera in cameras) {
        _log(
          'Camera detected: name=${camera.name}, lens=${camera.lensDirection}, sensor=${camera.sensorOrientation}',
        );
      }
      if (cameras.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'No camera was detected on this Windows device.';
        });
        return;
      }

      final preferredDirection =
          widget.options.preferredCameraDevice == CameraDevice.front
          ? CameraLensDirection.front
          : CameraLensDirection.back;

      final selectedCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == preferredDirection,
        orElse: () => cameras.first,
      );

      final presetCandidates = const [
        ResolutionPreset.veryHigh,
        ResolutionPreset.high,
        ResolutionPreset.medium,
        ResolutionPreset.low,
      ];

      CameraController? controller;
      Object? lastError;
      ResolutionPreset? resolvedPreset;

      for (final preset in presetCandidates) {
        _log('Trying camera preset: ${preset.name}');
        final candidate = CameraController(
          selectedCamera,
          preset,
          enableAudio: false,
        );
        try {
          await candidate.initialize();
          _log('Camera initialized successfully with preset ${preset.name}.');
          controller = candidate;
          resolvedPreset = preset;
          break;
        } catch (error) {
          _log('Camera init failed with preset ${preset.name}: $error');
          lastError = error;
          await candidate.dispose();
        }
      }

      if (controller == null) {
        throw lastError ?? Exception('Unknown Windows camera error.');
      }

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _loading = false;
        _resolutionUsed = resolvedPreset?.name;
      });
      _log('Windows camera ready. Using preset ${resolvedPreset?.name}.');
    } catch (error) {
      _log('Windows camera initialization failed: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Windows camera could not be initialized.\n\n'
            'Check that your webcam works in the Windows Camera app and that Camera access plus Let desktop apps access your camera are enabled in Windows Privacy settings.\n\n'
            'Details: $error';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }

    setState(() => _capturing = true);
    try {
      _log('Capturing photo...');
      final photo = await controller.takePicture();
      _log('Photo captured successfully: ${photo.path}');
      if (!mounted) return;
      Navigator.of(context).pop(photo);
    } catch (error) {
      _log('Photo capture failed: $error');
      if (!mounted) return;
      setState(() => _capturing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not capture a photo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF161225),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Windows Camera',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xFF231A36),
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      height: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _loading = true;
                                        _error = null;
                                      });
                                      _initializeCamera();
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                        color: Colors.white24,
                                      ),
                                    ),
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('Retry camera'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : CameraPreview(_controller!),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [veryDarkPurple, deepPurple, vibrantOrange],
                  ),
                  image: const DecorationImage(
                    image: AssetImage('assets/textures/texture.jpg'),
                    fit: BoxFit.cover,
                    opacity: 0.16,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _resolutionUsed == null
                            ? 'Capture product photo using your Windows camera.'
                            : 'Capture product photo using your Windows camera. Resolution: $_resolutionUsed.',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _loading || _error != null || _capturing
                          ? null
                          : _capturePhoto,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: veryDarkPurple,
                      ),
                      icon: _capturing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.camera_alt_rounded),
                      label: Text(_capturing ? 'Capturing' : 'Capture'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
