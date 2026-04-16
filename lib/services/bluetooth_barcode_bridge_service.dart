import 'dart:async';

import 'package:flutter/services.dart';

class BluetoothBridgePeer {
  const BluetoothBridgePeer({
    required this.name,
    required this.address,
    this.isConnected = false,
    this.isBonded = false,
  });

  final String name;
  final String address;
  final bool isConnected;
  final bool isBonded;

  factory BluetoothBridgePeer.fromMap(Map<dynamic, dynamic> map) {
    return BluetoothBridgePeer(
      name: (map['name'] ?? 'Unknown device').toString(),
      address: (map['address'] ?? '').toString(),
      isConnected: map['isConnected'] == true,
      isBonded: map['isBonded'] == true,
    );
  }
}

class BluetoothBridgeState {
  const BluetoothBridgeState({
    required this.isSupported,
    required this.platform,
    required this.isBluetoothAvailable,
    required this.isBluetoothEnabled,
    required this.isServerRunning,
    required this.isConnected,
    required this.isDiscovering,
    this.connectionName,
    this.connectionAddress,
    this.localDeviceName,
    this.localDeviceAddress,
    this.serviceUuid,
    this.lastError,
    this.statusMessage,
  });

  final bool isSupported;
  final String platform;
  final bool isBluetoothAvailable;
  final bool isBluetoothEnabled;
  final bool isServerRunning;
  final bool isConnected;
  final bool isDiscovering;
  final String? connectionName;
  final String? connectionAddress;
  final String? localDeviceName;
  final String? localDeviceAddress;
  final String? serviceUuid;
  final String? lastError;
  final String? statusMessage;

  bool get isAndroid => platform == 'android';
  bool get isWindows => platform == 'windows';

  factory BluetoothBridgeState.unsupported() {
    return const BluetoothBridgeState(
      isSupported: false,
      platform: 'unsupported',
      isBluetoothAvailable: false,
      isBluetoothEnabled: false,
      isServerRunning: false,
      isConnected: false,
      isDiscovering: false,
      statusMessage:
          'Bluetooth barcode bridge is not available on this device.',
    );
  }

  factory BluetoothBridgeState.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return BluetoothBridgeState.unsupported();
    }

    return BluetoothBridgeState(
      isSupported: map['isSupported'] == true,
      platform: (map['platform'] ?? 'unsupported').toString(),
      isBluetoothAvailable: map['isBluetoothAvailable'] == true,
      isBluetoothEnabled: map['isBluetoothEnabled'] == true,
      isServerRunning: map['isServerRunning'] == true,
      isConnected: map['isConnected'] == true,
      isDiscovering: map['isDiscovering'] == true,
      connectionName: _nullableString(map['connectionName']),
      connectionAddress: _nullableString(map['connectionAddress']),
      localDeviceName: _nullableString(map['localDeviceName']),
      localDeviceAddress: _nullableString(map['localDeviceAddress']),
      serviceUuid: _nullableString(map['serviceUuid']),
      lastError: _nullableString(map['lastError']),
      statusMessage: _nullableString(map['statusMessage']),
    );
  }

  static String? _nullableString(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }
}

class BluetoothBarcodeBridgeService {
  BluetoothBarcodeBridgeService._();

  static final BluetoothBarcodeBridgeService instance =
      BluetoothBarcodeBridgeService._();

  static const MethodChannel _channel = MethodChannel(
    'mutengesi/bluetooth_barcode_bridge',
  );

  final StreamController<BluetoothBridgeState> _stateController =
      StreamController<BluetoothBridgeState>.broadcast();
  final StreamController<String> _barcodeController =
      StreamController<String>.broadcast();

  BluetoothBridgeState _currentState = BluetoothBridgeState.unsupported();
  Timer? _pollTimer;
  bool _isRefreshing = false;

  BluetoothBridgeState get currentState => _currentState;
  Stream<BluetoothBridgeState> get stateStream => _stateController.stream;
  Stream<String> get barcodeStream => _barcodeController.stream;

  Future<void> startPolling() async {
    if (_pollTimer != null) return;
    await refresh();
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 900),
      (_) => unawaited(refresh()),
    );
  }

  Future<void> stopPolling() async {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<BluetoothBridgeState> refresh() async {
    if (_isRefreshing) {
      return _currentState;
    }

    _isRefreshing = true;
    try {
      final stateMap = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getState',
      );
      _currentState = BluetoothBridgeState.fromMap(stateMap);
      _stateController.add(_currentState);

      final barcodeList = await _channel.invokeListMethod<dynamic>(
        'takeReceivedBarcodes',
      );
      if (barcodeList != null) {
        for (final item in barcodeList) {
          final code = item?.toString().trim() ?? '';
          if (code.isNotEmpty) {
            _barcodeController.add(code);
          }
        }
      }
    } on MissingPluginException {
      _currentState = BluetoothBridgeState.unsupported();
      _stateController.add(_currentState);
    } finally {
      _isRefreshing = false;
    }

    return _currentState;
  }

  Future<List<BluetoothBridgePeer>> getPairedDevices() async {
    final rawDevices = await _channel.invokeListMethod<dynamic>(
      'getPairedDevices',
    );
    if (rawDevices == null) {
      return const <BluetoothBridgePeer>[];
    }

    return rawDevices
        .whereType<Map<dynamic, dynamic>>()
        .map(BluetoothBridgePeer.fromMap)
        .toList(growable: false);
  }

  Future<List<BluetoothBridgePeer>> getDiscoveredDevices() async {
    final rawDevices = await _channel.invokeListMethod<dynamic>(
      'getDiscoveredDevices',
    );
    if (rawDevices == null) {
      return const <BluetoothBridgePeer>[];
    }

    return rawDevices
        .whereType<Map<dynamic, dynamic>>()
        .map(BluetoothBridgePeer.fromMap)
        .toList(growable: false);
  }

  Future<BluetoothBridgeState> startDeviceDiscovery() async {
    try {
      await _channel.invokeMethod<void>('startDeviceDiscovery');
    } finally {
      await refresh();
    }
    return _currentState;
  }

  Future<BluetoothBridgeState> pairDevice(String address) async {
    try {
      await _channel.invokeMethod<void>('pairDevice', {'address': address});
    } finally {
      await refresh();
    }
    return _currentState;
  }

  Future<BluetoothBridgeState> startDesktopServer() async {
    try {
      await _channel.invokeMethod<void>('startDesktopServer');
    } finally {
      await refresh();
    }
    return _currentState;
  }

  Future<BluetoothBridgeState> stopDesktopServer() async {
    try {
      await _channel.invokeMethod<void>('stopDesktopServer');
    } finally {
      await refresh();
    }
    return _currentState;
  }

  Future<BluetoothBridgeState> connectToDevice(String address) async {
    try {
      await _channel.invokeMethod<void>('connectToDevice', {
        'address': address,
      });
    } finally {
      await refresh();
    }
    return _currentState;
  }

  Future<BluetoothBridgeState> disconnect() async {
    try {
      await _channel.invokeMethod<void>('disconnect');
    } finally {
      await refresh();
    }
    return _currentState;
  }

  Future<BluetoothBridgeState> sendBarcode(String barcode) async {
    try {
      await _channel.invokeMethod<void>('sendBarcode', {'barcode': barcode});
    } finally {
      await refresh();
    }
    return _currentState;
  }
}
