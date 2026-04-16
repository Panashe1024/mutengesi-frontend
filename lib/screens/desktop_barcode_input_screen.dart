import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/colors.dart';
import '../services/bluetooth_barcode_bridge_service.dart';

class DesktopBarcodeInputScreen extends StatefulWidget {
  const DesktopBarcodeInputScreen({super.key, required this.manualEntryResult});

  final String manualEntryResult;

  @override
  State<DesktopBarcodeInputScreen> createState() =>
      _DesktopBarcodeInputScreenState();
}

class _DesktopBarcodeInputScreenState extends State<DesktopBarcodeInputScreen> {
  final BluetoothBarcodeBridgeService _bluetoothBridge =
      BluetoothBarcodeBridgeService.instance;
  final TextEditingController _controller = TextEditingController();
  final FocusNode _receiverFocusNode = FocusNode();
  StreamSubscription<BluetoothBridgeState>? _bridgeStateSubscription;
  StreamSubscription<String>? _bridgeBarcodeSubscription;

  BluetoothBridgeState _bridgeState = BluetoothBridgeState.unsupported();
  bool _isPreparingReceiver = true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_refreshState);
    _receiverFocusNode.addListener(_refreshState);
    _bridgeStateSubscription = _bluetoothBridge.stateStream.listen(
      _handleBridgeState,
    );
    _bridgeBarcodeSubscription = _bluetoothBridge.barcodeStream.listen(
      _handleBluetoothBarcode,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusReceiver();
    });
    unawaited(_initializeBluetoothReceiver());
  }

  @override
  void dispose() {
    _bridgeStateSubscription?.cancel();
    _bridgeBarcodeSubscription?.cancel();
    unawaited(_bluetoothBridge.stopDesktopServer());
    _controller.removeListener(_refreshState);
    _receiverFocusNode.removeListener(_refreshState);
    _controller.dispose();
    _receiverFocusNode.dispose();
    super.dispose();
  }

  void _refreshState() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _initializeBluetoothReceiver() async {
    try {
      await _bluetoothBridge.startPolling();
      await _bluetoothBridge.startDesktopServer();
    } on PlatformException {
      await _bluetoothBridge.refresh();
    } finally {
      if (mounted) {
        setState(() {
          _isPreparingReceiver = false;
          _bridgeState = _bluetoothBridge.currentState;
        });
      }
    }
  }

  void _handleBridgeState(BluetoothBridgeState state) {
    if (!mounted) return;
    setState(() {
      _bridgeState = state;
      _isPreparingReceiver = false;
    });
  }

  void _handleBluetoothBarcode(String barcode) {
    if (!mounted) return;
    _controller.text = barcode;
    Navigator.of(context).pop(barcode);
  }

  void _focusReceiver() {
    FocusScope.of(context).requestFocus(_receiverFocusNode);
  }

  void _submitBarcode() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop(value);
  }

  void _useManualEntry() {
    Navigator.of(context).pop(widget.manualEntryResult);
  }

  @override
  Widget build(BuildContext context) {
    final capturedValue = _controller.text.trim();
    final hasCapturedValue = capturedValue.isNotEmpty;
    final isListening = _receiverFocusNode.hasFocus;
    final isBluetoothReady =
        _bridgeState.isServerRunning || _bridgeState.isConnected;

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
                Row(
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
                    TextButton.icon(
                      onPressed: _useManualEntry,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.keyboard_rounded),
                      label: const Text('Enter manually'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Desktop barcode receiver',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Camera barcode scanning stays on mobile. This desktop page starts the Windows Bluetooth receiver so the Android Barcode page can connect and send the scanned code here.',
                  style: GoogleFonts.inter(
                    color: white80,
                    fontSize: 14.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: SingleChildScrollView(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildStepCard(
                                icon: Icons.bluetooth_searching_rounded,
                                title: 'Pair the phone first',
                                message:
                                    'Pair the Android phone with this Windows PC in Bluetooth settings before opening the mobile Barcode page.',
                              ),
                              const SizedBox(height: 12),
                              _buildStepCard(
                                icon: Icons.phonelink_ring_rounded,
                                title: 'Connect from mobile',
                                message:
                                    'Open the mobile Barcode page, choose this PC, connect, then scan on the phone to send the code here.',
                              ),
                              const SizedBox(height: 12),
                              _buildStepCard(
                                icon: Icons.keyboard_alt_rounded,
                                title: 'Keyboard fallback still works',
                                message:
                                    'You can still use a USB scanner or any keyboard-style Bluetooth scanner by focusing the field below.',
                              ),
                              if (!_bridgeState.isSupported) ...[
                                const SizedBox(height: 12),
                                _buildStatusCard(
                                  label: 'Restart required',
                                  value:
                                      'This Bluetooth bridge uses native Windows code. Fully close and reopen the Windows app instead of using hot reload.',
                                  accentColor: warningOrange,
                                ),
                              ],
                              const SizedBox(height: 24),
                              _buildStatusCard(
                                label: 'Bluetooth receiver',
                                value: _isPreparingReceiver
                                    ? 'Starting the Windows Bluetooth receiver...'
                                    : (_bridgeState.statusMessage ??
                                          'The Bluetooth receiver is not ready yet.'),
                                accentColor: _bridgeState.isConnected
                                    ? successGreen
                                    : isBluetoothReady
                                    ? deepPurple
                                    : vibrantOrange,
                              ),
                              const SizedBox(height: 12),
                              _buildStatusCard(
                                label: 'This PC',
                                value:
                                    '${_bridgeState.localDeviceName ?? 'Windows PC'}${_bridgeState.localDeviceAddress == null ? '' : '\n${_bridgeState.localDeviceAddress}'}',
                                accentColor: vibrantOrange,
                              ),
                              const SizedBox(height: 12),
                              _buildStatusCard(
                                label: 'Connection',
                                value: _bridgeState.isConnected
                                    ? 'Phone connected: ${_bridgeState.connectionName ?? _bridgeState.connectionAddress ?? 'device'}'
                                    : 'Waiting for the phone to connect.',
                                accentColor: _bridgeState.isConnected
                                    ? successGreen
                                    : deepPurple,
                              ),
                              if (_bridgeState.lastError != null) ...[
                                const SizedBox(height: 12),
                                _buildStatusCard(
                                  label: 'Needs attention',
                                  value: _bridgeState.lastError!,
                                  accentColor: errorRed,
                                ),
                              ],
                              const SizedBox(height: 24),
                              Text(
                                'Scanner receiver',
                                style: GoogleFonts.poppins(
                                  color: veryDarkPurple,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: _focusReceiver,
                                child: Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF7F6FB),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: isListening
                                          ? vibrantOrange.withValues(alpha: 0.4)
                                          : deepPurple.withValues(alpha: 0.12),
                                      width: 1.4,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TextField(
                                        controller: _controller,
                                        focusNode: _receiverFocusNode,
                                        autofocus: true,
                                        autocorrect: false,
                                        enableSuggestions: false,
                                        textInputAction: TextInputAction.done,
                                        onSubmitted: (_) => _submitBarcode(),
                                        decoration: InputDecoration(
                                          hintText:
                                              'Scan with a paired scanner or Bluetooth phone',
                                          hintStyle: GoogleFonts.inter(
                                            color: veryDarkPurple.withValues(
                                              alpha: 0.4,
                                            ),
                                          ),
                                          prefixIcon: const Icon(
                                            Icons.qr_code_2_rounded,
                                            color: vibrantOrange,
                                          ),
                                          suffixIcon: IconButton(
                                            onPressed: _focusReceiver,
                                            tooltip: 'Connect scanner',
                                            icon: Icon(
                                              isListening
                                                  ? Icons
                                                        .bluetooth_connected_rounded
                                                  : Icons
                                                        .bluetooth_searching_rounded,
                                              color: isListening
                                                  ? successGreen
                                                  : deepPurple,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: hasCapturedValue
                                              ? successGreen.withValues(
                                                  alpha: 0.12,
                                                )
                                              : vibrantOrange.withValues(
                                                  alpha: 0.1,
                                                ),
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 2,
                                              ),
                                              child: Icon(
                                                hasCapturedValue
                                                    ? Icons.check_circle_rounded
                                                    : isListening
                                                    ? Icons
                                                          .radio_button_checked_rounded
                                                    : Icons
                                                          .info_outline_rounded,
                                                color: hasCapturedValue
                                                    ? successGreen
                                                    : vibrantOrange,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                hasCapturedValue
                                                    ? 'Captured value: $capturedValue'
                                                    : isListening
                                                    ? 'Receiver is focused and ready for a USB scanner or keyboard-style Bluetooth scanner.'
                                                    : 'Focus the receiver for keyboard-style scanners, or send from the mobile Barcode page.',
                                                style: GoogleFonts.inter(
                                                  color: veryDarkPurple,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.45,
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
                              const SizedBox(height: 24),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _focusReceiver,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: deepPurple,
                                        side: BorderSide(
                                          color: deepPurple.withValues(
                                            alpha: 0.22,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 15,
                                        ),
                                      ),
                                      icon: Icon(
                                        isListening
                                            ? Icons.keyboard_alt_rounded
                                            : Icons.center_focus_strong_rounded,
                                      ),
                                      label: Text(
                                        isListening
                                            ? 'Receiver focused'
                                            : 'Focus receiver',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: hasCapturedValue
                                          ? _submitBarcode
                                          : null,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: deepPurple,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 15,
                                        ),
                                      ),
                                      icon: const Icon(Icons.check_rounded),
                                      label: const Text('Use barcode'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepCard({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F6FB),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: vibrantOrange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: vibrantOrange),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.72),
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

  Widget _buildStatusCard({
    required String label,
    required String value,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F6FB),
        borderRadius: BorderRadius.circular(20),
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
