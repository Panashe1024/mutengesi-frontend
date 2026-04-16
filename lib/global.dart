import 'package:flutter/services.dart';
import 'package:flutter_barcode_sdk/dynamsoft_barcode.dart';
import 'package:flutter_barcode_sdk/flutter_barcode_sdk.dart';

const String dynamsoftBarcodeLicenseKey = String.fromEnvironment(
  'DYNAMSOFT_BARCODE_LICENSE',
  defaultValue: 'YOUR_DYNAMSOFT_LICENSE_KEY',
);

class BarcodeSdkException implements Exception {
  const BarcodeSdkException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BarcodeSdkGlobal {
  BarcodeSdkGlobal._();

  static FlutterBarcodeSdk? _reader;
  static Future<FlutterBarcodeSdk>? _initializingFuture;

  static Future<FlutterBarcodeSdk> ensureInitialized() {
    final existingReader = _reader;
    if (existingReader != null) {
      return Future<FlutterBarcodeSdk>.value(existingReader);
    }

    final inFlight = _initializingFuture;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _initialize();
    _initializingFuture = future;
    return future;
  }

  static Future<FlutterBarcodeSdk> _initialize() async {
    if (!_hasConfiguredLicense) {
      _initializingFuture = null;
      throw const BarcodeSdkException(
        'Dynamsoft is not ready because the Windows license key is still the placeholder.\n'
        'Replace `YOUR_DYNAMSOFT_LICENSE_KEY` in `lib/global.dart` or pass '
        '`--dart-define=DYNAMSOFT_BARCODE_LICENSE=YOUR_KEY`.',
      );
    }

    final reader = FlutterBarcodeSdk();

    try {
      final licenseResult = await reader.setLicense(dynamsoftBarcodeLicenseKey);
      if (licenseResult != 0) {
        throw BarcodeSdkException(
          'Dynamsoft license activation failed with code $licenseResult.\n'
          'Use a valid trial or production license key for Windows scanning.',
        );
      }

      final initResult = await reader.init();
      if (initResult != 0) {
        throw BarcodeSdkException(
          'Dynamsoft SDK initialization failed with code $initResult.',
        );
      }

      final formatResult = await reader.setBarcodeFormats(BarcodeFormat.ALL);
      if (formatResult != 0) {
        throw BarcodeSdkException(
          'Dynamsoft barcode format setup failed with code $formatResult.',
        );
      }

      _reader = reader;
      return reader;
    } on PlatformException catch (error) {
      throw BarcodeSdkException(
        'Dynamsoft SDK could not be initialized.\n'
        '${error.message ?? error.code}',
      );
    } finally {
      _initializingFuture = null;
    }
  }

  static bool get _hasConfiguredLicense {
    final trimmedKey = dynamsoftBarcodeLicenseKey.trim();
    return trimmedKey.isNotEmpty && trimmedKey != 'YOUR_DYNAMSOFT_LICENSE_KEY';
  }
}
