import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/colors.dart';
import 'product_image_focus_crop_screen.dart';

class ProductCameraCaptureScreen extends StatefulWidget {
  const ProductCameraCaptureScreen({super.key});

  @override
  State<ProductCameraCaptureScreen> createState() =>
      _ProductCameraCaptureScreenState();
}

class _ProductCameraCaptureScreenState
    extends State<ProductCameraCaptureScreen> {
  CameraController? _controller;
  bool _loading = true;
  bool _capturing = false;
  String? _error;
  Offset? _focusIndicator;
  Timer? _focusIndicatorTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_initializeCamera());
    });
  }

  @override
  void dispose() {
    _focusIndicatorTimer?.cancel();
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  Future<void> _initializeCamera() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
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

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await controller.initialize();

      try {
        await controller.setFocusMode(FocusMode.auto);
      } catch (_) {}

      try {
        await controller.setExposureMode(ExposureMode.auto);
      } catch (_) {}

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _loading = false;
      });
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _readableCameraError(error);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Product camera could not start on this device.\n$error';
        _loading = false;
      });
    }
  }

  String _readableCameraError(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
        return 'Camera permission was denied. Allow camera access, then try again.';
      case 'NoCamera':
        return 'No camera was detected on this device.';
      default:
        return error.description?.trim().isNotEmpty == true
            ? error.description!.trim()
            : 'The camera could not start right now.';
    }
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _capturing ||
        _loading) {
      return;
    }

    setState(() => _capturing = true);

    try {
      final photo = await controller.takePicture();
      final bytes = await photo.readAsBytes();
      if (!mounted) return;

      final croppedBytes = await Navigator.of(
        context,
        rootNavigator: true,
      ).push<Uint8List>(
        MaterialPageRoute(
          builder: (_) => ProductImageFocusCropScreen(imageBytes: bytes),
        ),
      );

      if (!mounted || croppedBytes == null) return;
      Navigator.of(context, rootNavigator: true).pop(croppedBytes);
    } on CameraException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_readableCameraError(error))));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not capture the product image.\n$error')),
      );
    } finally {
      if (mounted) {
        setState(() => _capturing = false);
      }
    }
  }

  Future<void> _setFocusPoint(
    TapDownDetails details,
    BoxConstraints constraints,
  ) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final relativePoint = Offset(
      (details.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0),
      (details.localPosition.dy / constraints.maxHeight).clamp(0.0, 1.0),
    );

    setState(() => _focusIndicator = details.localPosition);
    _focusIndicatorTimer?.cancel();
    _focusIndicatorTimer = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      setState(() => _focusIndicator = null);
    });

    try {
      await controller.setFocusPoint(relativePoint);
    } catch (_) {}

    try {
      await controller.setExposurePoint(relativePoint);
    } catch (_) {}
  }

  Widget _buildPreview() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.photo_camera_back_rounded,
                color: Colors.white70,
                size: 34,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(color: Colors.white70, height: 1.5),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _initializeCamera,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry camera'),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final frameWidth = constraints.maxWidth * 0.72;
        final frameHeight = constraints.maxHeight * 0.58;
        final frameLeft = (constraints.maxWidth - frameWidth) / 2;
        final frameTop = (constraints.maxHeight - frameHeight) / 2;

        return GestureDetector(
          onTapDown: (details) => _setFocusPoint(details, constraints),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(controller),
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                height: frameTop,
                child: Container(color: Colors.black.withValues(alpha: 0.32)),
              ),
              Positioned(
                left: 0,
                top: frameTop + frameHeight,
                right: 0,
                bottom: 0,
                child: Container(color: Colors.black.withValues(alpha: 0.32)),
              ),
              Positioned(
                left: 0,
                top: frameTop,
                width: frameLeft,
                height: frameHeight,
                child: Container(color: Colors.black.withValues(alpha: 0.32)),
              ),
              Positioned(
                right: 0,
                top: frameTop,
                width: frameLeft,
                height: frameHeight,
                child: Container(color: Colors.black.withValues(alpha: 0.32)),
              ),
              Positioned(
                left: frameLeft,
                top: frameTop,
                width: frameWidth,
                height: frameHeight,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: const Color(0xFFF6C447),
                      width: 2,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: frameLeft + 14,
                right: frameLeft + 14,
                bottom: frameTop - 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.46),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    'Keep the product inside the frame and tap anywhere to refocus before capture.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.84),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              if (_focusIndicator != null)
                Positioned(
                  left: _focusIndicator!.dx - 20,
                  top: _focusIndicator!.dy - 20,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: 1,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFF6C447),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111722),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Focused Camera',
                          style: GoogleFonts.spaceGrotesk(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Capture the product in the guide, then fine-tune the crop before saving.',
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.62),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A2331),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: _buildPreview(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Center the product, tap the preview if it looks soft, then capture.',
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _loading || _capturing || _error != null
                          ? null
                          : _capturePhoto,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF6C447),
                        foregroundColor: veryDarkPurple,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: _capturing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.camera_alt_rounded),
                      label: Text(
                        _capturing ? 'Capturing' : 'Capture',
                        style: GoogleFonts.spaceGrotesk(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
