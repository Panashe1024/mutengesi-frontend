import 'dart:async';
import 'dart:ui' as ui;

import 'package:crop_image/crop_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/colors.dart';
import '../services/product_background_removal_service.dart';

class ProductImageFocusCropScreen extends StatefulWidget {
  const ProductImageFocusCropScreen({super.key, required this.imageBytes});

  final Uint8List imageBytes;

  @override
  State<ProductImageFocusCropScreen> createState() =>
      _ProductImageFocusCropScreenState();
}

class _ProductImageFocusCropScreenState
    extends State<ProductImageFocusCropScreen> {
  final ProductBackgroundRemovalService _backgroundRemovalService =
      ProductBackgroundRemovalService.instance;

  late CropController _controller;
  late Uint8List _workingImageBytes = widget.imageBytes;
  Size? _workingImageSize;
  int _workingImageRevision = 0;
  int _metadataLoadGeneration = 0;

  bool _saving = false;
  bool _isPreparingTools = true;
  bool _isProcessingBackground = false;
  bool _tapToLiftAvailable = false;
  bool _tapToLiftMode = false;
  bool _automaticRemovalReady = false;
  bool _cropImageReady = false;

  CropController _createCropController({ui.Image? initialImage}) {
    final controller = CropController(
      aspectRatio: 1,
      defaultCrop: const Rect.fromLTRB(0.12, 0.08, 0.88, 0.84),
    );
    if (initialImage != null) {
      controller.image = initialImage;
    }
    controller.addListener(_handleCropControllerChanged);
    return controller;
  }

  @override
  void initState() {
    super.initState();
    _controller = _createCropController();
    unawaited(_loadWorkingImageMetadata(widget.imageBytes));
    unawaited(_prepareBackgroundTools());
  }

  @override
  void dispose() {
    _controller.removeListener(_handleCropControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _handleCropControllerChanged() {
    if (!mounted) return;

    final cropImageReady = _controller.getImage() != null;
    if (_cropImageReady == cropImageReady) return;

    setState(() => _cropImageReady = cropImageReady);
  }

  Future<void> _prepareBackgroundTools() async {
    var tapSupported = false;
    var automaticRemovalReady = false;

    try {
      tapSupported = await _backgroundRemovalService.isTapToLiftAvailable();
      if (_backgroundRemovalService.supportsAutomaticRemoval) {
        await _backgroundRemovalService.ensureAutomaticRemovalReady();
        automaticRemovalReady = true;
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _tapToLiftAvailable = tapSupported;
      _automaticRemovalReady = automaticRemovalReady;
      _isPreparingTools = false;
    });
  }

  Future<void> _loadWorkingImageMetadata(Uint8List bytes) async {
    final loadGeneration = ++_metadataLoadGeneration;
    final decoded = await decodeImageFromList(bytes);
    final imageSize = Size(decoded.width.toDouble(), decoded.height.toDouble());

    if (!mounted || loadGeneration != _metadataLoadGeneration) return;

    final previousController = _controller;
    previousController.removeListener(_handleCropControllerChanged);
    final nextController = _createCropController(initialImage: decoded);

    setState(() {
      _workingImageBytes = bytes;
      _workingImageSize = imageSize;
      _workingImageRevision++;
      _controller = nextController;
      _cropImageReady = true;
      _tapToLiftMode = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      previousController.dispose();
    });
  }

  Rect _imageDisplayRect(Size containerSize) {
    final imageSize = _workingImageSize;
    if (imageSize == null ||
        containerSize.width <= 0 ||
        containerSize.height <= 0) {
      return Offset.zero & containerSize;
    }

    final imageAspect = imageSize.width / imageSize.height;
    final containerAspect = containerSize.width / containerSize.height;

    if (imageAspect > containerAspect) {
      final width = containerSize.width;
      final height = width / imageAspect;
      return Rect.fromLTWH(
        0,
        (containerSize.height - height) / 2,
        width,
        height,
      );
    }

    final height = containerSize.height;
    final width = height * imageAspect;
    return Rect.fromLTWH((containerSize.width - width) / 2, 0, width, height);
  }

  Future<void> _removeBackgroundAutomatically({bool showError = true}) async {
    if (_isProcessingBackground || !_automaticRemovalReady) return;

    setState(() {
      _isProcessingBackground = true;
      _tapToLiftMode = false;
    });

    try {
      final removedBytes = await _backgroundRemovalService.removeBackground(
        _workingImageBytes,
      );
      if (!mounted || removedBytes == null) return;
      await _loadWorkingImageMetadata(removedBytes);
    } catch (error) {
      if (!mounted || !showError) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Background removal could not finish.\n$error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessingBackground = false);
      }
    }
  }

  Future<void> _liftTappedProduct(
    TapDownDetails details,
    BoxConstraints constraints,
  ) async {
    if (!_tapToLiftMode ||
        !_tapToLiftAvailable ||
        _isProcessingBackground ||
        _workingImageSize == null) {
      return;
    }

    final displayRect = _imageDisplayRect(constraints.biggest);
    if (!displayRect.contains(details.localPosition)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tap directly on the product inside the picture.'),
        ),
      );
      return;
    }

    final tapInsideImage = details.localPosition - displayRect.topLeft;
    setState(() => _isProcessingBackground = true);

    try {
      final liftedBytes = await _backgroundRemovalService.liftSubjectAtPoint(
        imageBytes: _workingImageBytes,
        tapOffset: tapInsideImage,
        displayedImageSize: displayRect.size,
      );
      if (!mounted || liftedBytes == null) return;
      await _loadWorkingImageMetadata(liftedBytes);
    } on PlatformException catch (error) {
      if (!mounted) return;
      final message = error.message?.trim().isNotEmpty == true
          ? error.message!
          : 'Could not isolate the tapped product.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not isolate the tapped product.\n$error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingBackground = false;
          _tapToLiftMode = false;
        });
      }
    }
  }

  Future<void> _saveCrop() async {
    if (_saving || !_cropImageReady || _controller.getImage() == null) return;
    setState(() => _saving = true);

    try {
      final bitmap = await _controller.croppedBitmap();
      final data = await bitmap.toByteData(format: ui.ImageByteFormat.png);
      bitmap.dispose();
      if (!mounted) return;
      if (data == null) {
        Navigator.of(context).pop();
        return;
      }

      Navigator.of(
        context,
      ).pop(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _bottomActionBar() {
    final rotateEnabled =
        !_saving && !_isProcessingBackground && _cropImageReady;
    final liftEnabled =
        !_saving &&
        !_isPreparingTools &&
        !_isProcessingBackground &&
        _cropImageReady;
    final removeEnabled = liftEnabled;
    final saveEnabled = rotateEnabled;
    final primaryActionColor = const Color(0xFFF6C447);
    final disabledLightColor = Colors.white.withValues(alpha: 0.68);
    final disabledAccentColor = primaryActionColor.withValues(alpha: 0.74);

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: const Color(0xFF111722),
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: rotateEnabled ? _controller.rotateRight : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      disabledForegroundColor: disabledLightColor,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: Icon(
                      Icons.rotate_90_degrees_cw_rounded,
                      color: rotateEnabled ? Colors.white : disabledLightColor,
                    ),
                    label: Text(
                      'Rotate',
                      style: GoogleFonts.inter(
                        color: rotateEnabled
                            ? Colors.white
                            : disabledLightColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_tapToLiftAvailable) ...[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: liftEnabled
                          ? () {
                              setState(() => _tapToLiftMode = true);
                            }
                          : null,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primaryActionColor,
                        disabledForegroundColor: disabledAccentColor,
                        side: BorderSide(
                          color: primaryActionColor.withValues(alpha: 0.5),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: Icon(
                        _tapToLiftMode
                            ? Icons.touch_app_rounded
                            : Icons.auto_fix_high_rounded,
                        color: liftEnabled
                            ? primaryActionColor
                            : disabledAccentColor,
                      ),
                      label: Text(
                        _tapToLiftMode ? 'Tap Product' : 'Lift Product',
                        style: GoogleFonts.spaceGrotesk(
                          color: liftEnabled
                              ? primaryActionColor
                              : disabledAccentColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  if (_automaticRemovalReady) ...[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: removeEnabled
                          ? _removeBackgroundAutomatically
                          : null,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor: disabledLightColor,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: Icon(
                        Icons.layers_clear_rounded,
                        color: removeEnabled
                            ? Colors.white
                            : disabledLightColor,
                      ),
                      label: Text(
                        'Remove BG',
                        style: GoogleFonts.spaceGrotesk(
                          color: removeEnabled
                              ? Colors.white
                              : disabledLightColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: saveEnabled ? _saveCrop : null,
                style: FilledButton.styleFrom(
                  backgroundColor: primaryActionColor,
                  disabledBackgroundColor: primaryActionColor.withValues(
                    alpha: 0.72,
                  ),
                  foregroundColor: veryDarkPurple,
                  disabledForegroundColor: veryDarkPurple.withValues(
                    alpha: 0.82,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.check_rounded,
                        color: veryDarkPurple.withValues(
                          alpha: saveEnabled ? 1 : 0.82,
                        ),
                      ),
                label: Text(
                  _cropImageReady ? 'Use Product Image' : 'Preparing Image',
                  style: GoogleFonts.spaceGrotesk(
                    color: veryDarkPurple.withValues(
                      alpha: saveEnabled ? 1 : 0.82,
                    ),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111722),
      bottomNavigationBar: _bottomActionBar(),
      body: SafeArea(
        bottom: false,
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
                          'Focus Product',
                          style: GoogleFonts.spaceGrotesk(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _tapToLiftAvailable
                              ? 'Tap the product to lift it like iPhone Photos, or use Remove BG only when you want it.'
                              : 'Center the product inside the frame, then crop or remove the background.',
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
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6C447),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.center_focus_strong_rounded,
                        color: veryDarkPurple,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _tapToLiftMode
                            ? 'Tap directly on the product in the image to pull it out from the background.'
                            : _tapToLiftAvailable
                            ? 'Use Lift Product on iPhone, or press Remove BG on supported devices, then fine-tune the crop.'
                            : 'Only the area inside the crop frame will be used for the product image.',
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A2331),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CropImage(
                              key: ValueKey(_workingImageRevision),
                              controller: _controller,
                              image: Image.memory(
                                _workingImageBytes,
                                key: ValueKey(_workingImageRevision),
                                fit: BoxFit.contain,
                              ),
                              gridColor: Colors.white.withValues(alpha: 0.24),
                              gridInnerColor: Colors.white.withValues(
                                alpha: 0.18,
                              ),
                              gridCornerColor: const Color(0xFFF6C447),
                              gridCornerSize: 24,
                            ),
                            if (_tapToLiftMode && _tapToLiftAvailable)
                              Positioned.fill(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTapDown: (details) =>
                                      _liftTappedProduct(details, constraints),
                                  child: Container(
                                    color: Colors.black.withValues(alpha: 0.12),
                                    padding: const EdgeInsets.all(16),
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.44,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                        ),
                                        child: Text(
                                          'Tap the product now',
                                          style: GoogleFonts.spaceGrotesk(
                                            color: Colors.white,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (_isPreparingTools || _isProcessingBackground)
                              Positioned.fill(
                                child: Container(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF111722),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: Color(0xFFF6C447),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            _isPreparingTools
                                                ? 'Preparing background tools'
                                                : 'Removing background',
                                            style: GoogleFonts.inter(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
