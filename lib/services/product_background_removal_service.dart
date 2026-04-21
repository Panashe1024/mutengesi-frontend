import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_background_remover/image_background_remover.dart';

class ProductBackgroundRemovalService {
  ProductBackgroundRemovalService._();

  static final ProductBackgroundRemovalService instance =
      ProductBackgroundRemovalService._();

  static const MethodChannel _iosSubjectLiftChannel = MethodChannel(
    'mutengesi/product_subject_lift',
  );

  bool _backgroundModelReady = false;

  bool get supportsAutomaticRemoval {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  bool get supportsTapToLift {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<bool> isTapToLiftAvailable() async {
    if (!supportsTapToLift) return false;

    try {
      return await _iosSubjectLiftChannel.invokeMethod<bool>('isAvailable') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> ensureAutomaticRemovalReady() async {
    if (!supportsAutomaticRemoval || _backgroundModelReady) return;
    await BackgroundRemover.instance.initializeOrt();
    _backgroundModelReady = true;
  }

  Future<Uint8List?> removeBackground(Uint8List imageBytes) async {
    if (!supportsAutomaticRemoval) return null;
    await ensureAutomaticRemovalReady();
    return BackgroundRemover.instance.removeBgBytes(
      imageBytes,
      threshold: 0.55,
      smoothMask: true,
      enhanceEdges: true,
    );
  }

  Future<Uint8List?> liftSubjectAtPoint({
    required Uint8List imageBytes,
    required Offset tapOffset,
    required Size displayedImageSize,
  }) async {
    if (!supportsTapToLift) return null;

    final result = await _iosSubjectLiftChannel
        .invokeMethod<Uint8List>('liftSubjectAtPoint', <String, Object>{
          'imageBytes': imageBytes,
          'tapX': tapOffset.dx,
          'tapY': tapOffset.dy,
          'viewWidth': displayedImageSize.width,
          'viewHeight': displayedImageSize.height,
        });

    return result;
  }
}
