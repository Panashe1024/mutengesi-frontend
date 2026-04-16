import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../constants/colors.dart';
import '../services/auth_service.dart';
import '../services/bluetooth_barcode_bridge_service.dart';
import '../services/scan_sound_service.dart';
import '../widgets/app_texture_overlay.dart';
import 'barcode_scanner_screen.dart';
import 'desktop_barcode_input_screen.dart';
import 'login/login.dart';

enum HomeSection {
  overview,
  receive,
  register,
  returns,
  invoices,
  quotations,
  stock,
  barcode,
  branches,
  businesses,
  reports,
  income,
  expenses,
  sound,
}

class _MetricData {
  const _MetricData({
    required this.title,
    required this.value,
    required this.change,
    required this.icon,
    required this.accent,
    this.highlighted = false,
  });

  final String title;
  final String value;
  final String change;
  final IconData icon;
  final Color accent;
  final bool highlighted;
}

class _LoginActivity {
  const _LoginActivity({
    required this.name,
    required this.loginTime,
    required this.logoutTime,
    required this.duration,
    required this.color,
  });

  final String name;
  final String loginTime;
  final String logoutTime;
  final String duration;
  final Color color;
}

class _BranchData {
  const _BranchData({
    required this.name,
    required this.business,
    required this.totalSales,
    required this.region,
    required this.color,
  });

  final String name;
  final String business;
  final String totalSales;
  final String region;
  final Color color;
}

class _BusinessData {
  const _BusinessData({
    required this.name,
    required this.branches,
    required this.sales,
    required this.category,
  });

  final String name;
  final int branches;
  final String sales;
  final String category;
}

class _CalendarEventData {
  const _CalendarEventData({
    required this.time,
    required this.title,
    required this.place,
    required this.color,
  });

  final String time;
  final String title;
  final String place;
  final Color color;
}

class _ChatMessageData {
  const _ChatMessageData({
    required this.text,
    required this.isUser,
    required this.time,
  });

  final String text;
  final bool isUser;
  final String time;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeSection section = HomeSection.overview;
  bool productsOpen = false;
  bool? collapsedOverride;
  bool loggingOut = false;
  String salesWindow = 'Today';
  String currentBranch = 'Harare CBD';
  bool salesAnalysisHover = false;
  int selectedCalendarEvent = 0;
  late final List<_CalendarEventData> calendarEvents;
  final ImagePicker _imagePicker = ImagePicker();
  final BluetoothBarcodeBridgeService _bluetoothBridge =
      BluetoothBarcodeBridgeService.instance;
  final TextEditingController _productNameController = TextEditingController();
  final TextEditingController _barcodeController = TextEditingController();
  final TextEditingController _skuController = TextEditingController();
  final TextEditingController _brandController = TextEditingController();
  final TextEditingController _unitController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  StreamSubscription<BluetoothBridgeState>? _bridgeStateSubscription;
  StreamSubscription<String>? _bridgeBarcodeSubscription;
  Uint8List? _productPhotoBytes;
  String? _productPhotoLabel;
  String? _selectedCategory = 'Groceries';
  BluetoothBridgeState _bridgeState = BluetoothBridgeState.unsupported();
  List<BluetoothBridgePeer> _bridgePeers = const <BluetoothBridgePeer>[];
  bool _isLoadingBridgePeers = false;
  bool _isRunningBridgeAction = false;
  String? _selectedBridgeAddress;
  String? _lastMobileBridgeBarcode;
  String? _lastDesktopBridgeBarcode;
  bool _scanSoundEnabled = true;
  ScanSoundType _scanSoundType = ScanSoundType.click;
  bool _isLoadingScanSoundSettings = true;
  bool _isSavingScanSoundSettings = false;
  final List<String> _productCategories = const [
    'Groceries',
    'Beverages',
    'Household',
    'Personal Care',
    'Electronics',
    'Office Supplies',
    'Pharmacy',
    'Other',
  ];

  final metrics = const [
    _MetricData(
      title: 'Total Sales Today',
      value: '\$24,800',
      change: '18% above last week',
      icon: Icons.point_of_sale_rounded,
      accent: vibrantOrange,
      highlighted: true,
    ),
    _MetricData(
      title: 'Available Balance',
      value: '\$12,400',
      change: 'Updated 10 mins ago',
      icon: Icons.account_balance_wallet_rounded,
      accent: deepPurple,
    ),
    _MetricData(
      title: 'Paid Purchase Invoice',
      value: '12',
      change: '4 settled this morning',
      icon: Icons.payments_rounded,
      accent: successGreen,
    ),
    _MetricData(
      title: 'Expired Stock',
      value: '2',
      change: '2 SKUs need action',
      icon: Icons.warning_amber_rounded,
      accent: warningOrange,
    ),
  ];

  final aiMessages = const [
    _ChatMessageData(
      text: 'Your POS revenue is up 18%. Refill fast-moving lines before 2 PM.',
      isUser: false,
      time: '09:12',
    ),
    _ChatMessageData(
      text: 'Last hour had 3 voided sales. Check cashier reversals.',
      isUser: false,
      time: '09:18',
    ),
    _ChatMessageData(
      text: 'Show me branches with the highest sales growth.',
      isUser: true,
      time: '09:20',
    ),
  ];

  final branches = const [
    _BranchData(
      name: 'Harare CBD',
      business: 'Mutengesi Traders',
      totalSales: '\$8.4k',
      region: 'Central',
      color: vibrantOrange,
    ),
    _BranchData(
      name: 'Bulawayo Main',
      business: 'Mutengesi Traders',
      totalSales: '\$6.2k',
      region: 'West',
      color: deepPurple,
    ),
    _BranchData(
      name: 'Mutare East',
      business: 'Mutengesi Foods',
      totalSales: '\$4.9k',
      region: 'East',
      color: successGreen,
    ),
    _BranchData(
      name: 'Gweru Central',
      business: 'Mutengesi Wholesale',
      totalSales: '\$3.7k',
      region: 'Midlands',
      color: warningOrange,
    ),
  ];

  final businesses = const [
    _BusinessData(
      name: 'Mutengesi Traders',
      branches: 4,
      sales: '\$19.2k',
      category: 'Retail + POS',
    ),
    _BusinessData(
      name: 'Mutengesi Foods',
      branches: 3,
      sales: '\$11.4k',
      category: 'Fast Moving',
    ),
    _BusinessData(
      name: 'Mutengesi Wholesale',
      branches: 2,
      sales: '\$8.5k',
      category: 'B2B Supply',
    ),
  ];

  final loginActivities = const [
    _LoginActivity(
      name: 'Alexandra Deff',
      loginTime: '08:02',
      logoutTime: '17:10',
      duration: '9h 08m',
      color: successGreen,
    ),
    _LoginActivity(
      name: 'Edwin Achieng',
      loginTime: '08:11',
      logoutTime: '16:42',
      duration: '8h 31m',
      color: warningOrange,
    ),
    _LoginActivity(
      name: 'Isaac Olawale',
      loginTime: '07:54',
      logoutTime: '15:26',
      duration: '7h 32m',
      color: deepPurple,
    ),
    _LoginActivity(
      name: 'David Osho',
      loginTime: '09:03',
      logoutTime: '18:00',
      duration: '8h 57m',
      color: vibrantOrange,
    ),
  ];

  @override
  void initState() {
    super.initState();
    calendarEvents = [
      const _CalendarEventData(
        time: '09:00 AM',
        title: 'Cash-up and POS audit',
        place: 'Harare CBD',
        color: deepPurple,
      ),
      const _CalendarEventData(
        time: '11:00 AM',
        title: 'Supplier dispatch review',
        place: 'Bulawayo Main',
        color: warningOrange,
      ),
      const _CalendarEventData(
        time: '02:00 PM',
        title: 'Branch sales sync',
        place: 'Mutare East',
        color: vibrantOrange,
      ),
    ];
    _bridgeStateSubscription = _bluetoothBridge.stateStream.listen(
      _handleBridgeStateUpdated,
    );
    _bridgeBarcodeSubscription = _bluetoothBridge.barcodeStream.listen(
      _handleBridgeBarcodeReceived,
    );
    unawaited(_loadScanSoundSettings());
    unawaited(_initializeBluetoothBridge());
  }

  Future<void> logout() async {
    if (loggingOut) return;
    setState(() => loggingOut = true);
    await AuthService().logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MutengesiLoginPage()),
      (route) => false,
    );
  }

  void select(HomeSection next) {
    setState(() {
      section = next;
      if (_isProductSection(next)) {
        productsOpen = true;
      }
    });
    if (!kIsWeb && next == HomeSection.barcode) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        unawaited(_refreshBridgePeers());
      } else if (defaultTargetPlatform == TargetPlatform.windows) {
        unawaited(_bluetoothBridge.refresh());
      }
    }
    if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _loadScanSoundSettings() async {
    final settings = await ScanSoundService.loadSettings();
    if (!mounted) return;
    setState(() {
      _scanSoundEnabled = settings.enabled;
      _scanSoundType = settings.type;
      _isLoadingScanSoundSettings = false;
    });
  }

  Future<void> _setScanSoundEnabled(bool enabled) async {
    setState(() {
      _scanSoundEnabled = enabled;
      _isSavingScanSoundSettings = true;
    });
    await ScanSoundService.setEnabled(enabled);
    if (!mounted) return;
    setState(() {
      _isSavingScanSoundSettings = false;
    });
  }

  Future<void> _setScanSoundType(ScanSoundType type) async {
    setState(() {
      _scanSoundType = type;
      _isSavingScanSoundSettings = true;
    });
    await ScanSoundService.setType(type);
    if (!mounted) return;
    setState(() {
      _isSavingScanSoundSettings = false;
    });
  }

  bool _isProductSection(HomeSection section) {
    return section == HomeSection.receive ||
        section == HomeSection.register ||
        section == HomeSection.returns ||
        section == HomeSection.invoices ||
        section == HomeSection.quotations ||
        section == HomeSection.stock;
  }

  bool get _supportsNativeCameraCapture {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.windows;
  }

  bool get _supportsBarcodeScanning {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.windows;
  }

  bool get _isDesktopLikePlatform {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  String get _barcodeFieldHint {
    if (_isDesktopLikePlatform) {
      return 'Tap to receive a barcode from an external scanner or Bluetooth phone';
    }
    return _supportsBarcodeScanning
        ? 'Tap to scan a barcode or type it manually'
        : 'Tap to enter barcode manually';
  }

  String get _pictureFieldHint => _supportsNativeCameraCapture
      ? 'Tap to choose camera or gallery'
      : 'Tap to choose an image from this device';

  Future<void> _initializeBluetoothBridge() async {
    await _bluetoothBridge.startPolling();
    if (!mounted) return;

    try {
      await _bluetoothBridge.refresh();
    } catch (_) {
      await _bluetoothBridge.refresh();
    }

    if (!mounted) return;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await _refreshBridgePeers(showErrors: false);
    }
  }

  void _handleBridgeStateUpdated(BluetoothBridgeState state) {
    if (!mounted) return;

    setState(() {
      _bridgeState = state;
      if (state.connectionAddress != null &&
          state.connectionAddress!.isNotEmpty) {
        _selectedBridgeAddress = state.connectionAddress;
      }
    });
  }

  void _handleBridgeBarcodeReceived(String barcode) {
    if (!mounted) return;
    setState(() {
      _lastDesktopBridgeBarcode = barcode;
      if (_isDesktopLikePlatform) {
        _barcodeController.text = barcode;
      }
    });

    if (_isDesktopLikePlatform &&
        (section == HomeSection.barcode || _isProductSection(section))) {
      _showTransientMessage('Barcode received from phone: $barcode');
    }
  }

  void _showTransientMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _desktopReceiverErrorMessage(String? message) {
    final text = message?.trim();
    if (text == null || text.isEmpty) {
      return 'The desktop Bluetooth receiver could not start.';
    }

    if (_bridgeState.isWindows &&
        (text.contains('Windows error 10050') ||
            text.contains('could not bind'))) {
      return 'Bluetooth is off on this PC. Turn on Bluetooth in Windows settings, then press Start receiver again.';
    }

    return text;
  }

  Future<void> _runBridgeAction(Future<void> Function() action) async {
    if (_isRunningBridgeAction) return;
    setState(() {
      _isRunningBridgeAction = true;
    });

    try {
      await action();
    } finally {
      if (mounted) {
        setState(() {
          _isRunningBridgeAction = false;
        });
      }
    }
  }

  List<BluetoothBridgePeer> get _availableBridgePeers => _bridgePeers;

  BluetoothBridgePeer? get _selectedBridgePeer {
    final selectedAddress = _selectedBridgeAddress;
    if (selectedAddress == null || selectedAddress.isEmpty) {
      return null;
    }

    for (final peer in _availableBridgePeers) {
      if (peer.address == selectedAddress) {
        return peer;
      }
    }

    return null;
  }

  Future<void> _refreshBridgePeers({bool showErrors = true}) async {
    if (_isLoadingBridgePeers) return;

    setState(() {
      _isLoadingBridgePeers = true;
    });

    try {
      final pairedPeers = await _bluetoothBridge.getPairedDevices();
      if (!mounted) return;

      String? selectedAddress = _selectedBridgeAddress;
      if (!pairedPeers.any((peer) => peer.address == selectedAddress)) {
        final connectedPeer = pairedPeers.where((peer) => peer.isConnected);
        if (connectedPeer.isNotEmpty) {
          selectedAddress = connectedPeer.first.address;
        } else if (pairedPeers.isNotEmpty) {
          selectedAddress = pairedPeers.first.address;
        } else {
          selectedAddress = null;
        }
      }

      setState(() {
        _bridgePeers = pairedPeers;
        _selectedBridgeAddress = selectedAddress;
      });
    } on PlatformException catch (error) {
      if (showErrors) {
        _showTransientMessage(
          error.message ?? 'Could not read paired Bluetooth devices.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingBridgePeers = false;
        });
      }
    }
  }

  Future<void> _toggleMobileBridgeConnection() async {
    await _runBridgeAction(() async {
      try {
        if (_bridgeState.isConnected) {
          await _bluetoothBridge.disconnect();
          _showTransientMessage('Phone disconnected from the PC.');
          return;
        }

        final selectedPeer = _selectedBridgePeer;
        final selectedAddress = selectedPeer?.address;
        if (selectedAddress == null || selectedAddress.isEmpty) {
          _showTransientMessage('Choose the paired Windows PC first.');
          return;
        }

        await _bluetoothBridge.connectToDevice(selectedAddress);
        _showTransientMessage('Phone connected to the PC.');
      } on PlatformException catch (error) {
        _showTransientMessage(
          error.message ?? 'The phone could not connect to the PC.',
        );
      }
    });
  }

  Future<void> _showBluetoothConnectionInstructions() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final isAndroidBridge =
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
        final steps = isAndroidBridge
            ? const [
                'Open the Windows app and go to Barcode.',
                'On the PC, start the receiver only when you are ready to connect.',
                'Pair the phone with the Windows PC in Bluetooth settings first.',
                'Back on the phone, tap Refresh device list.',
                'Choose the paired PC, then tap Connect to PC.',
                'After the phone says Connected, scan and send the barcode.',
                'Go back to the register screen to see the barcode recorded there.',
              ]
            : const [
                'Turn on Bluetooth on both the Windows PC and the Android phone.',
                'Open Barcode on this PC and press Start receiver when you are ready.',
                'Pair the phone with this PC in Windows Bluetooth settings first.',
                'On the phone, open Barcode, refresh the device list, and tap Connect to PC.',
                'Once connected, scan on the phone and the barcode will arrive here.',
                'Go back to the register screen to see the barcode recorded there.',
              ];

        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x24000000),
                  blurRadius: 30,
                  offset: Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: vibrantOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.bluetooth_connected_rounded,
                        color: vibrantOrange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'How to connect',
                        style: GoogleFonts.poppins(
                          color: veryDarkPurple,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...steps.asMap().entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: deepPurple.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${entry.key + 1}',
                            style: GoogleFonts.inter(
                              color: deepPurple,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            entry.value,
                            style: GoogleFonts.inter(
                              color: veryDarkPurple,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _toggleDesktopBridgeServer() async {
    await _runBridgeAction(() async {
      try {
        if (_bridgeState.isServerRunning) {
          await _bluetoothBridge.stopDesktopServer();
          _showTransientMessage('Desktop barcode receiver stopped.');
        } else {
          await _bluetoothBridge.startDesktopServer();
          _showTransientMessage('Desktop barcode receiver is ready.');
        }
      } on PlatformException catch (error) {
        _showTransientMessage(_desktopReceiverErrorMessage(error.message));
      }
    });
  }

  Future<void> _sendBarcodeToPc(String barcode) async {
    await _runBridgeAction(() async {
      try {
        await _bluetoothBridge.sendBarcode(barcode);
        if (!mounted) return;
        setState(() {
          _lastMobileBridgeBarcode = barcode;
        });
        _showTransientMessage('Barcode sent to the PC: $barcode');
      } on PlatformException catch (error) {
        _showTransientMessage(
          error.message ?? 'The barcode could not be sent to the PC.',
        );
      }
    });
  }

  Future<void> _scanAndSendBarcodeFromPhone() async {
    if (!_bridgeState.isConnected) {
      _showTransientMessage('Connect the phone to the PC first.');
      return;
    }

    try {
      final scannedCode = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
      );

      if (!mounted || scannedCode == null) return;

      String? valueToSend;
      if (scannedCode == barcodeManualEntryResult) {
        valueToSend = await _promptManualBarcode(
          initialValue: _lastMobileBridgeBarcode ?? '',
        );
      } else {
        valueToSend = scannedCode.trim();
      }

      if (valueToSend == null || valueToSend.isEmpty) return;
      await _sendBarcodeToPc(valueToSend);
    } catch (error) {
      _showTransientMessage(
        'Mobile barcode scanning could not start. You can enter the code manually.',
      );
    }
  }

  @override
  void dispose() {
    _bridgeStateSubscription?.cancel();
    _bridgeBarcodeSubscription?.cancel();
    unawaited(_bluetoothBridge.stopPolling());
    _productNameController.dispose();
    _barcodeController.dispose();
    _skuController.dispose();
    _brandController.dispose();
    _unitController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final mobile = width < 980;
        final tablet = width >= 980 && width < 1280;
        final shouldCollapse = width < 1280;
        final sidebarCollapsed =
            !mobile && (collapsedOverride ?? shouldCollapse);
        final compactTopBar = !mobile && (sidebarCollapsed || width < 1180);

        return Scaffold(
          backgroundColor: const Color(0xFFF2EDE6),
          drawer: mobile ? Drawer(child: _sidebar(mini: false)) : null,
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(mobile ? 12 : 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(34),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFF7F3EC),
                        Color(0xFFF4EEE5),
                        Color(0xFFEFE7DD),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 38,
                        offset: Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0.22,
                          child: Image.asset(
                            'assets/textures/texture.jpg',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const Positioned.fill(child: AppTextureOverlay()),
                      Row(
                        children: [
                          if (!mobile)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: sidebarCollapsed ? 104 : 285,
                              padding: const EdgeInsets.all(10),
                              child: _sidebar(mini: sidebarCollapsed),
                            ),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                mobile ? 14 : 10,
                                mobile ? 14 : 10,
                                mobile ? 14 : 18,
                                mobile ? 14 : 18,
                              ),
                              child: Column(
                                children: [
                                  _topBar(
                                    mobile,
                                    sidebarCollapsed: sidebarCollapsed,
                                    compactDesktop: compactTopBar,
                                  ),
                                  const SizedBox(height: 16),
                                  Expanded(
                                    child: SingleChildScrollView(
                                      padding: EdgeInsets.only(
                                        right: mobile ? 0 : 4,
                                        bottom: mobile ? 10 : 4,
                                      ),
                                      child: _content(mobile, tablet),
                                    ),
                                  ),
                                ],
                              ),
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
        );
      },
    );
  }

  Widget _topBar(
    bool mobile, {
    required bool sidebarCollapsed,
    required bool compactDesktop,
  }) {
    return Builder(
      builder: (context) => Row(
        children: [
          _circleIconButton(
            icon: mobile
                ? Icons.menu_rounded
                : sidebarCollapsed
                ? Icons.menu_open_rounded
                : Icons.menu_rounded,
            onTap: mobile
                ? () => Scaffold.of(context).openDrawer()
                : () => setState(() => collapsedOverride = !sidebarCollapsed),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    color: veryDarkPurple.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      compactDesktop ? 'Search' : 'Search task',
                      style: GoogleFonts.inter(
                        color: veryDarkPurple.withValues(alpha: 0.38),
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (!mobile && !compactDesktop)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3EEE6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'Ctrl F',
                        style: GoogleFonts.inter(
                          color: veryDarkPurple.withValues(alpha: 0.5),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (!mobile && !compactDesktop) ...[
            _circleIconButton(icon: Icons.mail_outline_rounded, onTap: () {}),
            const SizedBox(width: 10),
            _circleIconButton(
              icon: Icons.notifications_none_rounded,
              onTap: () {},
            ),
            const SizedBox(width: 12),
          ],
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compactDesktop ? 8 : 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [vibrantOrange, deepPurple],
                    ),
                  ),
                  child: Center(
                    child: Text(
                      'MU',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (!mobile && !compactDesktop) ...[
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mutengesi User',
                        style: GoogleFonts.poppins(
                          color: veryDarkPurple,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        'merchant@mutengesi.com',
                        style: GoogleFonts.inter(
                          color: veryDarkPurple.withValues(alpha: 0.45),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebar({required bool mini}) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF5F1EA),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(mini ? 16 : 20, 18, mini ? 16 : 20, 8),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [vibrantOrange, deepPurple],
                    ),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.white,
                  ),
                ),
                if (!mini) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mutengesi',
                          style: GoogleFonts.poppins(
                            color: veryDarkPurple,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        Text(
                          'Merchant space',
                          style: GoogleFonts.inter(
                            color: veryDarkPurple.withValues(alpha: 0.45),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(mini ? 12 : 16, 8, mini ? 12 : 16, 10),
            child: _branchSelectorCard(mini),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: mini ? 12 : 16,
                vertical: 12,
              ),
              children: [
                if (!mini)
                  Padding(
                    padding: const EdgeInsets.only(left: 10, bottom: 10),
                    child: Text(
                      'MENU',
                      style: GoogleFonts.inter(
                        color: veryDarkPurple.withValues(alpha: 0.35),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                _navTile(
                  icon: Icons.space_dashboard_rounded,
                  label: 'Dashboard',
                  mini: mini,
                  selected: section == HomeSection.overview,
                  onTap: () => select(HomeSection.overview),
                ),
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.inventory_2_rounded,
                  label: 'Products',
                  mini: mini,
                  selected: _isProductSection(section),
                  onTap: () {
                    setState(() => productsOpen = !productsOpen);
                  },
                  trailing: mini
                      ? null
                      : Icon(
                          productsOpen
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: veryDarkPurple.withValues(alpha: 0.6),
                        ),
                ),
                if (productsOpen && !mini) ...[
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Receive',
                    selected: section == HomeSection.receive,
                    onTap: () => select(HomeSection.receive),
                  ),
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Register',
                    selected: section == HomeSection.register,
                    onTap: () => select(HomeSection.register),
                  ),
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Returns',
                    selected: section == HomeSection.returns,
                    onTap: () => select(HomeSection.returns),
                  ),
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Invoices',
                    selected: section == HomeSection.invoices,
                    onTap: () => select(HomeSection.invoices),
                  ),
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Quotations',
                    selected: section == HomeSection.quotations,
                    onTap: () => select(HomeSection.quotations),
                  ),
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Stock Overview',
                    selected: section == HomeSection.stock,
                    onTap: () => select(HomeSection.stock),
                  ),
                ],
                if (productsOpen && mini) ...[
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.move_to_inbox_rounded,
                    section == HomeSection.receive,
                    () => select(HomeSection.receive),
                  ),
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.add_box_rounded,
                    section == HomeSection.register,
                    () => select(HomeSection.register),
                  ),
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.keyboard_return_rounded,
                    section == HomeSection.returns,
                    () => select(HomeSection.returns),
                  ),
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.receipt_long_rounded,
                    section == HomeSection.invoices,
                    () => select(HomeSection.invoices),
                  ),
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.description_rounded,
                    section == HomeSection.quotations,
                    () => select(HomeSection.quotations),
                  ),
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.query_stats_rounded,
                    section == HomeSection.stock,
                    () => select(HomeSection.stock),
                  ),
                ],
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.bluetooth_searching_rounded,
                  label: 'Barcode',
                  mini: mini,
                  selected: section == HomeSection.barcode,
                  onTap: () => select(HomeSection.barcode),
                ),
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.storefront_rounded,
                  label: 'Branches',
                  mini: mini,
                  selected: section == HomeSection.branches,
                  onTap: () => select(HomeSection.branches),
                ),
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.apartment_rounded,
                  label: 'Businesses',
                  mini: mini,
                  selected: section == HomeSection.businesses,
                  onTap: () => select(HomeSection.businesses),
                ),
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.bar_chart_rounded,
                  label: 'Reports',
                  mini: mini,
                  selected: section == HomeSection.reports,
                  onTap: () => select(HomeSection.reports),
                ),
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.trending_up_rounded,
                  label: 'Income',
                  mini: mini,
                  selected: section == HomeSection.income,
                  onTap: () => select(HomeSection.income),
                ),
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.trending_down_rounded,
                  label: 'Expenses',
                  mini: mini,
                  selected: section == HomeSection.expenses,
                  onTap: () => select(HomeSection.expenses),
                ),
                const SizedBox(height: 8),
                _navTile(
                  icon: Icons.volume_up_rounded,
                  label: 'Sound',
                  mini: mini,
                  selected: section == HomeSection.sound,
                  onTap: () => select(HomeSection.sound),
                ),
                if (!mini) ...[
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.only(left: 10, bottom: 10),
                    child: Text(
                      'GENERAL',
                      style: GoogleFonts.inter(
                        color: veryDarkPurple.withValues(alpha: 0.35),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  _plainMenuRow(
                    Icons.settings_outlined,
                    'Settings',
                    onTap: () => select(HomeSection.sound),
                  ),
                  const SizedBox(height: 8),
                  _plainMenuRow(Icons.help_outline_rounded, 'Help'),
                ],
              ],
            ),
          ),
          if (!mini) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  onTap: loggingOut ? null : logout,
                  borderRadius: BorderRadius.circular(16),
                  child: Ink(
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [veryDarkPurple, deepPurple, vibrantOrange],
                      ),
                      image: const DecorationImage(
                        image: AssetImage('assets/textures/texture.jpg'),
                        fit: BoxFit.cover,
                        opacity: 0.18,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 18,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Center(
                      child: loggingOut
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.logout_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Log out',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _navTile({
    required IconData icon,
    required String label,
    required bool mini,
    required bool selected,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    final activeColor = selected ? vibrantOrange : veryDarkPurple;
    return Material(
      color: selected
          ? vibrantOrange.withValues(alpha: 0.1)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: mini ? 0 : 12,
            vertical: 14,
          ),
          child: Row(
            mainAxisAlignment: mini
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              if (selected && !mini)
                Container(
                  width: 4,
                  height: 24,
                  decoration: BoxDecoration(
                    color: vibrantOrange,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              if (selected && !mini) const SizedBox(width: 10),
              Icon(icon, color: activeColor, size: 22),
              if (!mini) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      color: activeColor,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _subNavTile({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 18),
      child: Material(
        color: selected
            ? deepPurple.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected
                        ? vibrantOrange
                        : deepPurple.withValues(alpha: 0.35),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      color: selected
                          ? veryDarkPurple
                          : veryDarkPurple.withValues(alpha: 0.66),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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

  Widget _miniChildTile(IconData icon, bool selected, VoidCallback onTap) {
    return Material(
      color: selected ? deepPurple.withValues(alpha: 0.08) : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(
            icon,
            color: selected
                ? vibrantOrange
                : veryDarkPurple.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }

  Widget _plainMenuRow(IconData icon, String label, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: veryDarkPurple.withValues(alpha: 0.55), size: 20),
            const SizedBox(width: 12),
            Text(
              label,
              style: GoogleFonts.inter(
                color: veryDarkPurple.withValues(alpha: 0.62),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _branchSelectorCard(bool mini) {
    final current = branches.firstWhere(
      (branch) => branch.name == currentBranch,
      orElse: () => branches.first,
    );

    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      tooltip: 'Switch branch',
      color: Colors.white,
      elevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      onSelected: (value) => setState(() => currentBranch = value),
      itemBuilder: (context) => branches
          .map(
            (branch) => PopupMenuItem<String>(
              value: branch.name,
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: branch.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${branch.name} - ${branch.business}',
                      style: GoogleFonts.inter(
                        color: veryDarkPurple,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: mini ? 12 : 14,
          vertical: mini ? 10 : 12,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: deepPurple.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: current.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.storefront_rounded,
                color: current.color,
                size: 20,
              ),
            ),
            if (!mini) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current branch',
                      style: GoogleFonts.inter(
                        color: veryDarkPurple.withValues(alpha: 0.42),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      current.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: veryDarkPurple,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      current.business,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: veryDarkPurple.withValues(alpha: 0.45),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                color: veryDarkPurple.withValues(alpha: 0.65),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _worldMapCard({required bool compact}) {
    return Container(
      height: compact ? 268 : 288,
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: deepPurple.withValues(alpha: 0.08)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0E000000),
            blurRadius: 18,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: compact ? 4 : 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Campaign Reach',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.42),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '12 country',
                    style: GoogleFonts.poppins(
                      color: veryDarkPurple,
                      fontSize: compact ? 24 : 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'User Reached',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.42),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '180,807,839 user',
                    style: GoogleFonts.poppins(
                      color: veryDarkPurple,
                      fontSize: compact ? 24 : 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Period',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.42),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '9 month',
                    style: GoogleFonts.poppins(
                      color: veryDarkPurple,
                      fontSize: compact ? 24 : 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'Updated 2s ago',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.45),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () {},
                  style: TextButton.styleFrom(
                    foregroundColor: vibrantOrange,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    alignment: Alignment.centerLeft,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(
                    'Click to refresh',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: compact ? 6 : 7,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFDFCF8), Color(0xFFF0E9DD)],
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0.14,
                        child: Image.asset(
                          'assets/textures/texture.jpg',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Icon(
                        Icons.public_rounded,
                        size: compact ? 240 : 300,
                        color: veryDarkPurple.withValues(alpha: 0.06),
                      ),
                    ),
                    Align(
                      alignment: const Alignment(-0.72, -0.68),
                      child: _countryCallout(
                        flagAsset: 'assets/flags/ca.png',
                        country: 'Canada',
                        value: '87,142',
                      ),
                    ),
                    Align(
                      alignment: const Alignment(-0.02, -0.76),
                      child: _countryCallout(
                        flagAsset: 'assets/flags/de.png',
                        country: 'Germany',
                        value: '90,069',
                      ),
                    ),
                    Align(
                      alignment: const Alignment(0.64, -0.08),
                      child: _countryCallout(
                        flagAsset: 'assets/flags/id.png',
                        country: 'Indonesia',
                        value: '120,904',
                      ),
                    ),
                    Align(
                      alignment: const Alignment(-0.18, 0.56),
                      child: _countryCallout(
                        flagAsset: 'assets/flags/uy.png',
                        country: 'Uruguay',
                        value: '85,321',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _countryCallout({
    required String flagAsset,
    required String country,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF31384A),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x16000000),
            blurRadius: 14,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: ClipOval(child: Image.asset(flagAsset, fit: BoxFit.cover)),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                country,
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _content(bool mobile, bool tablet) {
    switch (section) {
      case HomeSection.overview:
        return _overview(mobile, tablet: tablet);
      case HomeSection.receive:
        return _moduleSection(
          mobile: mobile,
          title: 'Receive Products',
          subtitle:
              'Track incoming deliveries, confirm quantities, and post stock into inventory.',
          accent: vibrantOrange,
          icon: Icons.move_to_inbox_rounded,
          points: const [
            'Review incoming purchase orders',
            'Confirm delivered quantities',
            'Record damages or shortages',
            'Post approved items to stock',
          ],
        );
      case HomeSection.register:
        return _registerProductsSection(mobile);
      case HomeSection.returns:
        return _moduleSection(
          mobile: mobile,
          title: 'Returns',
          subtitle:
              'Capture returned goods, restock approved items, and trace reverse sales.',
          accent: warningOrange,
          icon: Icons.keyboard_return_rounded,
          points: const [
            'Record returned POS items',
            'Restock approved products',
            'Track refund reasons',
            'Reconcile return totals',
          ],
        );
      case HomeSection.invoices:
        return _moduleSection(
          mobile: mobile,
          title: 'Invoices',
          subtitle:
              'Review sales invoices, purchase invoices, and approval states.',
          accent: successGreen,
          icon: Icons.receipt_long_rounded,
          points: const [
            'Track paid purchase invoices',
            'Review customer sales invoices',
            'Spot overdue balances quickly',
            'Export finance-ready records',
          ],
        );
      case HomeSection.quotations:
        return _moduleSection(
          mobile: mobile,
          title: 'Quotations',
          subtitle:
              'Create and compare quotations before turning them into sales orders.',
          accent: deepPurple,
          icon: Icons.description_rounded,
          points: const [
            'Build new sales quotations',
            'Compare supplier offers',
            'Send quotes for approval',
            'Convert quotes into invoices',
          ],
        );
      case HomeSection.stock:
        return _stockOverview(mobile);
      case HomeSection.barcode:
        return _barcodeBridgeSection(mobile);
      case HomeSection.branches:
        return _branchesSection(mobile);
      case HomeSection.businesses:
        return _businessesSection(mobile);
      case HomeSection.reports:
        return _reportsSection(mobile);
      case HomeSection.income:
        return _financeSection(
          mobile,
          title: 'Income',
          subtitle: 'Cash inflow across sales and collections',
          accent: successGreen,
          icon: Icons.trending_up_rounded,
          value: '\$48,920',
          secondaryValue: '\$18,430 collected today',
        );
      case HomeSection.expenses:
        return _financeSection(
          mobile,
          title: 'Expenses',
          subtitle: 'Operational spend and supplier outflow',
          accent: warningOrange,
          icon: Icons.trending_down_rounded,
          value: '\$21,680',
          secondaryValue: '\$6,200 due this week',
        );
      case HomeSection.sound:
        return _soundSection(mobile);
    }
  }

  Widget _soundSection(bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sound',
          style: GoogleFonts.poppins(
            fontSize: mobile ? 28 : 34,
            fontWeight: FontWeight.w700,
            color: veryDarkPurple,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Control the confirmation sound that plays after a successful barcode scan.',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: veryDarkPurple.withValues(alpha: 0.48),
          ),
        ),
        const SizedBox(height: 18),
        _panel(
          title: 'Scan sound',
          subtitle:
              'Turn the scan beep on or off, choose the tone, and preview it before scanning.',
          trailing: _isSavingScanSoundSettings
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: const Color(0xFFF8F4EE),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: vibrantOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: vibrantOrange,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Play a sound after scan',
                            style: GoogleFonts.poppins(
                              color: veryDarkPurple,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _isLoadingScanSoundSettings
                                ? 'Loading your sound settings...'
                                : 'Current sound: ${ScanSoundService.labelFor(_scanSoundType)}',
                            style: GoogleFonts.inter(
                              color: veryDarkPurple.withValues(alpha: 0.52),
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _scanSoundEnabled,
                      onChanged: _isLoadingScanSoundSettings
                          ? null
                          : (value) => _setScanSoundEnabled(value),
                      activeThumbColor: vibrantOrange,
                      activeTrackColor: vibrantOrange.withValues(alpha: 0.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Choose sound',
                style: GoogleFonts.poppins(
                  color: veryDarkPurple,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: ScanSoundType.values.map((type) {
                  final selected = _scanSoundType == type;
                  return ChoiceChip(
                    label: Text(ScanSoundService.labelFor(type)),
                    selected: selected,
                    onSelected:
                        !_scanSoundEnabled || _isLoadingScanSoundSettings
                        ? null
                        : (_) => _setScanSoundType(type),
                    selectedColor: vibrantOrange.withValues(alpha: 0.16),
                    side: BorderSide(
                      color: selected
                          ? vibrantOrange
                          : deepPurple.withValues(alpha: 0.16),
                    ),
                    labelStyle: GoogleFonts.inter(
                      color: selected ? vibrantOrange : veryDarkPurple,
                      fontWeight: FontWeight.w700,
                    ),
                    backgroundColor: Colors.white,
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                ScanSoundService.descriptionFor(_scanSoundType),
                style: GoogleFonts.inter(
                  color: veryDarkPurple.withValues(alpha: 0.52),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: !_scanSoundEnabled || _isLoadingScanSoundSettings
                    ? null
                    : () => ScanSoundService.playSoundType(_scanSoundType),
                style: FilledButton.styleFrom(
                  backgroundColor: veryDarkPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Play preview'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _overview(bool mobile, {required bool tablet}) {
    final compactMetrics = mobile || tablet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _dashboardHeader(mobile),
        const SizedBox(height: 18),
        GridView.builder(
          itemCount: metrics.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: compactMetrics ? 2 : 4,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: mobile ? 184 : (tablet ? 198 : 208),
          ),
          itemBuilder: (context, index) => _metricCard(metrics[index]),
        ),
        const SizedBox(height: 18),
        if (mobile) ...[
          _worldMapCard(compact: true),
          const SizedBox(height: 14),
          _analyticsCard(mobile: true),
          const SizedBox(height: 14),
          _teamCard(),
          const SizedBox(height: 14),
          _aiChatCard(mobile: true),
          const SizedBox(height: 14),
          _calendarCard(mobile: true),
          const SizedBox(height: 14),
          _branchesCard(),
          const SizedBox(height: 14),
          _incomeExpenseCard(mobile: true),
          const SizedBox(height: 14),
          _companyStatsCard(),
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    _worldMapCard(compact: tablet),
                    const SizedBox(height: 14),
                    _analyticsCard(mobile: false),
                    const SizedBox(height: 14),
                    _teamCard(),
                    const SizedBox(height: 14),
                    _aiChatCard(mobile: false),
                    const SizedBox(height: 14),
                    _incomeExpenseCard(mobile: false),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    _calendarCard(mobile: false),
                    const SizedBox(height: 14),
                    _branchesCard(),
                    _companyStatsCard(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _dashboardHeader(bool mobile) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: GoogleFonts.poppins(
                  fontSize: mobile ? 28 : 34,
                  fontWeight: FontWeight.w700,
                  color: veryDarkPurple,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Plan, prioritize, and keep your inventory operations moving with ease.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: veryDarkPurple.withValues(alpha: 0.48),
                ),
              ),
            ],
          ),
        ),
        if (!mobile) ...[
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Product'),
            style: OutlinedButton.styleFrom(
              foregroundColor: veryDarkPurple,
              side: BorderSide(color: deepPurple.withValues(alpha: 0.28)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: veryDarkPurple,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Text(
              'Import Data',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    );
  }

  Widget _metricCard(_MetricData metric) {
    final isHighlighted = metric.highlighted;
    final isBalance = metric.title == 'Available Balance';
    final hasTexture = isHighlighted || isBalance;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final phone = screenWidth < 700;
    final compact = screenWidth < 1280;
    final textColor = isHighlighted ? Colors.white : veryDarkPurple;
    final subColor = isHighlighted
        ? white80
        : veryDarkPurple.withValues(alpha: 0.46);

    return Container(
      padding: EdgeInsets.all(phone ? 14 : 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: isHighlighted
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [veryDarkPurple, deepPurple, vibrantOrange],
              )
            : isBalance
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFDFBF7),
                  Color(0xFFF3E7D8),
                  Color(0xFFF9F4ED),
                ],
              )
            : null,
        color: isHighlighted
            ? null
            : isBalance
            ? const Color(0xFFFAF6F0)
            : Colors.white,
        image: hasTexture
            ? DecorationImage(
                image: AssetImage('assets/textures/texture.jpg'),
                fit: BoxFit.cover,
                opacity: isHighlighted ? 0.18 : 0.15,
              )
            : null,
        backgroundBlendMode: hasTexture ? BlendMode.softLight : null,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0E000000),
            blurRadius: 18,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: phone ? 38 : 42,
                height: phone ? 38 : 42,
                decoration: BoxDecoration(
                  color: isHighlighted
                      ? Colors.white.withValues(alpha: 0.16)
                      : metric.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  metric.icon,
                  size: phone ? 20 : 22,
                  color: isHighlighted ? Colors.white : metric.accent,
                ),
              ),
              const Spacer(),
              if (isHighlighted)
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  color: Colors.white,
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  onSelected: (value) => setState(() => salesWindow = value),
                  itemBuilder: (context) => ['Today', 'This Week', 'This Month']
                      .map(
                        (item) => PopupMenuItem<String>(
                          value: item,
                          child: Text(
                            item,
                            style: GoogleFonts.inter(
                              color: veryDarkPurple,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          salesWindow,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: phone ? 10 : 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: phone ? 2 : 4),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                )
              else
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isHighlighted
                        ? Colors.white.withValues(alpha: 0.14)
                        : const Color(0xFFF3EEE6),
                  ),
                  child: Icon(
                    Icons.arrow_outward_rounded,
                    size: 18,
                    color: textColor,
                  ),
                ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                metric.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: subColor,
                  fontSize: phone ? 10.5 : 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: phone ? 4 : 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  metric.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: textColor,
                    fontSize: compact ? (phone ? 22 : 25) : 31,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(height: phone ? 4 : 8),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: phone ? 8 : 10,
                  vertical: phone ? 5 : 6,
                ),
                decoration: BoxDecoration(
                  color: isHighlighted
                      ? Colors.white.withValues(alpha: 0.12)
                      : metric.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  metric.change,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: isHighlighted ? white90 : metric.accent,
                    fontSize: phone ? 9.5 : 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _analyticsCard({required bool mobile}) {
    return MouseRegion(
      onEnter: (_) {
        if (!mobile) setState(() => salesAnalysisHover = true);
      },
      onExit: (_) {
        if (!mobile) setState(() => salesAnalysisHover = false);
      },
      child: _panel(
        title: 'Sales Analysis',
        subtitle: salesAnalysisHover
            ? 'Hovering reveals weekly dollar movement'
            : 'Weekly POS, invoice, and inventory movement',
        trailing: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: salesAnalysisHover
                ? vibrantOrange.withValues(alpha: 0.12)
                : deepPurple.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            salesAnalysisHover ? '\$24,800 today' : salesWindow,
            style: GoogleFonts.inter(
              color: salesAnalysisHover ? vibrantOrange : veryDarkPurple,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        child: SizedBox(
          height: mobile ? 176 : 220,
          child: BarChart(
            BarChartData(
              maxY: 10,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: 2,
                getDrawingHorizontalLine: (value) =>
                    const FlLine(color: Color(0xFFE8E1D7), strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) {
                      const days = [
                        'Sun',
                        'Mon',
                        'Tue',
                        'Wed',
                        'Thu',
                        'Fri',
                        'Sat',
                      ];
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          days[value.toInt()],
                          style: GoogleFonts.inter(
                            color: veryDarkPurple.withValues(alpha: 0.55),
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => veryDarkPurple,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final dollars = _formatUsd((rod.toY * 1000).round());
                    return BarTooltipItem(
                      dollars,
                      GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
              barGroups: [
                _softBar(0, 5.2, deepPurple.withValues(alpha: 0.35)),
                _softBar(1, 7.1, veryDarkPurple),
                _softBar(2, 6.2, vibrantOrange.withValues(alpha: 0.75)),
                _softBar(3, 8.0, deepPurple),
                _softBar(4, 4.6, deepPurple.withValues(alpha: 0.28)),
                _softBar(5, 5.4, vibrantOrange.withValues(alpha: 0.45)),
                _softBar(6, 4.9, deepPurple.withValues(alpha: 0.32)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _aiChatCard({required bool mobile}) {
    return _panel(
      title: 'AI Assistant',
      subtitle: 'Recommendations, observations, and live guidance',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: vibrantOrange.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Online',
          style: GoogleFonts.inter(
            color: vibrantOrange,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mobile)
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 126,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F1E8),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: LineChart(
                      LineChartData(
                        minY: 0,
                        maxY: 10,
                        borderData: FlBorderData(show: false),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: 2,
                          getDrawingHorizontalLine: (value) => const FlLine(
                            color: Color(0xFFDCD3C7),
                            strokeWidth: 1,
                          ),
                        ),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            isCurved: true,
                            color: deepPurple,
                            barWidth: 4,
                            spots: const [
                              FlSpot(0, 2.4),
                              FlSpot(1, 3.2),
                              FlSpot(2, 5.1),
                              FlSpot(3, 4.4),
                              FlSpot(4, 6.3),
                              FlSpot(5, 7.6),
                            ],
                            belowBarData: BarAreaData(
                              show: true,
                              color: deepPurple.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      _aiInsightChip(
                        'Recommendation',
                        'Reorder fast-moving items before 2 PM.',
                        vibrantOrange,
                      ),
                      const SizedBox(height: 10),
                      _aiInsightChip(
                        'Observation',
                        'Harare CBD is outperforming the other branches.',
                        successGreen,
                      ),
                      const SizedBox(height: 10),
                      _aiInsightChip(
                        'Alert',
                        'Two expired stock items need write-off approval.',
                        warningOrange,
                      ),
                    ],
                  ),
                ),
              ],
            )
          else ...[
            Container(
              height: 108,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F1E8),
                borderRadius: BorderRadius.circular(18),
              ),
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: 10,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 2,
                    getDrawingHorizontalLine: (value) =>
                        const FlLine(color: Color(0xFFDCD3C7), strokeWidth: 1),
                  ),
                  titlesData: const FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: deepPurple,
                      barWidth: 4,
                      spots: const [
                        FlSpot(0, 2.4),
                        FlSpot(1, 3.2),
                        FlSpot(2, 5.1),
                        FlSpot(3, 4.4),
                        FlSpot(4, 6.3),
                        FlSpot(5, 7.6),
                      ],
                      belowBarData: BarAreaData(
                        show: true,
                        color: deepPurple.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _aiInsightChip(
              'Recommendation',
              'Reorder fast-moving items before 2 PM.',
              vibrantOrange,
              compact: true,
            ),
            const SizedBox(height: 10),
            _aiInsightChip(
              'Observation',
              'Harare CBD is outperforming the other branches.',
              successGreen,
              compact: true,
            ),
            const SizedBox(height: 10),
            _aiInsightChip(
              'Alert',
              'Two expired stock items need write-off approval.',
              warningOrange,
              compact: true,
            ),
          ],
          const SizedBox(height: 14),
          ...aiMessages.map(_chatBubble),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F0E8),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText:
                          'Ask Mutengesi AI about sales, branches, or stock',
                      hintStyle: GoogleFonts.inter(
                        color: veryDarkPurple.withValues(alpha: 0.4),
                        fontSize: 12,
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: veryDarkPurple,
                  ),
                  child: const Icon(
                    Icons.send_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aiInsightChip(
    String title,
    String message,
    Color color, {
    bool compact = false,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: GoogleFonts.inter(
              color: veryDarkPurple,
              fontSize: compact ? 11 : 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chatBubble(_ChatMessageData item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: item.isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: item.isUser ? veryDarkPurple : const Color(0xFFF6F0E8),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: item.isUser
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Text(
                item.text,
                style: GoogleFonts.inter(
                  color: item.isUser ? Colors.white : veryDarkPurple,
                  height: 1.45,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.time,
                style: GoogleFonts.inter(
                  color: item.isUser
                      ? Colors.white.withValues(alpha: 0.75)
                      : veryDarkPurple.withValues(alpha: 0.45),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _calendarCard({required bool mobile}) {
    final current = calendarEvents[selectedCalendarEvent];
    return _panel(
      title: 'Events Calendar',
      subtitle: 'Select or schedule a POS event',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: deepPurple.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
        ),
        child: TextButton.icon(
          onPressed: _openEventComposer,
          style: TextButton.styleFrom(
            foregroundColor: veryDarkPurple,
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.add_rounded, size: 16),
          label: Text(
            'Schedule',
            style: GoogleFonts.inter(
              color: veryDarkPurple,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Jan, 21 Tuesday',
            style: GoogleFonts.poppins(
              color: veryDarkPurple,
              fontWeight: FontWeight.w700,
              fontSize: mobile ? 22 : 24,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(
              7,
              (index) => _dayPill(
                ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][index],
                ['31', '9', '10', '3', '12', '20', '21'][index],
                index == 2 || index == 4 || index == 6,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: current.color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: current.color.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current.title,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${current.time} - ${current.place}',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.45),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Upcoming events',
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.55),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: mobile ? 182 : 212,
            child: ListView.separated(
              itemCount: calendarEvents.length,
              physics: const BouncingScrollPhysics(),
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) => _calendarEventRow(
                event: calendarEvents[index],
                selected: index == selectedCalendarEvent,
                onTap: () => setState(() => selectedCalendarEvent = index),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEventComposer() async {
    final titleController = TextEditingController();
    final placeController = TextEditingController();
    final times = const ['09:00 AM', '11:00 AM', '02:00 PM', '04:00 PM'];
    String selectedTime = times.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x20000000),
                  blurRadius: 30,
                  offset: Offset(0, 14),
                ),
              ],
            ),
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Schedule event',
                        style: GoogleFonts.poppins(
                          color: veryDarkPurple,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add a branch meeting, POS audit, or supplier visit.',
                        style: GoogleFonts.inter(
                          color: veryDarkPurple.withValues(alpha: 0.45),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: titleController,
                        decoration: InputDecoration(
                          labelText: 'Event title',
                          filled: true,
                          fillColor: const Color(0xFFF7F1E8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: placeController,
                        decoration: InputDecoration(
                          labelText: 'Branch or location',
                          filled: true,
                          fillColor: const Color(0xFFF7F1E8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedTime,
                        items: times
                            .map(
                              (time) => DropdownMenuItem<String>(
                                value: time,
                                child: Text(time),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setSheetState(() => selectedTime = value);
                        },
                        decoration: InputDecoration(
                          labelText: 'Time',
                          filled: true,
                          fillColor: const Color(0xFFF7F1E8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            final title = titleController.text.trim();
                            final place = placeController.text.trim();
                            if (title.isEmpty || place.isEmpty) return;

                            setState(() {
                              calendarEvents.add(
                                _CalendarEventData(
                                  time: selectedTime,
                                  title: title,
                                  place: place,
                                  color: _eventColorForTime(selectedTime),
                                ),
                              );
                              selectedCalendarEvent = calendarEvents.length - 1;
                            });
                            Navigator.of(sheetContext).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: veryDarkPurple,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            'Add Event',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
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
        );
      },
    );

    titleController.dispose();
    placeController.dispose();
  }

  Color _eventColorForTime(String time) {
    switch (time) {
      case '09:00 AM':
        return deepPurple;
      case '11:00 AM':
        return vibrantOrange;
      case '02:00 PM':
        return successGreen;
      case '04:00 PM':
        return warningOrange;
      default:
        return deepPurple;
    }
  }

  Widget _dayPill(String label, String day, bool active) {
    return Container(
      width: 44,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: active ? deepPurple : const Color(0xFFF6F0E8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: active
                  ? Colors.white
                  : veryDarkPurple.withValues(alpha: 0.38),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            day,
            style: GoogleFonts.inter(
              color: active ? Colors.white : veryDarkPurple,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendarEventRow({
    required _CalendarEventData event,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? event.color.withValues(alpha: 0.12)
          : const Color(0xFFF6F0E8),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: event.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: GoogleFonts.inter(
                        color: veryDarkPurple,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${event.time} - ${event.place}',
                      style: GoogleFonts.inter(
                        color: veryDarkPurple.withValues(alpha: 0.42),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, color: event.color, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _branchesCard() {
    return _panel(
      title: 'Branches',
      subtitle: 'All branch locations and total sales',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: deepPurple.withValues(alpha: 0.22)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '${branches.length} active',
          style: GoogleFonts.inter(
            color: veryDarkPurple,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
      child: Column(children: branches.map(_branchRow).toList()),
    );
  }

  Widget _branchRow(_BranchData item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.storefront_rounded, color: item.color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.business} - ${item.region}',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.4),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              item.totalSales,
              style: GoogleFonts.inter(
                color: item.color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _teamCard() {
    return _panel(
      title: 'Login Activity',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: deepPurple.withValues(alpha: 0.22)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Today',
          style: GoogleFonts.inter(
            color: veryDarkPurple,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
      child: Column(children: loginActivities.map(_teamRow).toList()),
    );
  }

  Widget _teamRow(_LoginActivity item) {
    final initials = item.name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0])
        .join();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [item.color, item.color.withValues(alpha: 0.5)],
              ),
            ),
            child: Center(
              child: Text(
                initials,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'In ${item.loginTime} - Out ${item.logoutTime}',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.42),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              item.duration,
              style: GoogleFonts.inter(
                color: item.color,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _incomeExpenseCard({required bool mobile}) {
    return _panel(
      title: 'Income & Expense',
      subtitle: 'Cash flow summary',
      child: Column(
        children: [
          SizedBox(
            height: mobile ? 150 : 170,
            child: BarChart(
              BarChartData(
                maxY: 12,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 3,
                  getDrawingHorizontalLine: (value) =>
                      const FlLine(color: Color(0xFFE8E1D7), strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        const labels = ['Income', 'Expense'];
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            labels[value.toInt()],
                            style: GoogleFonts.inter(
                              color: veryDarkPurple.withValues(alpha: 0.52),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  _softBar(0, 9.8, successGreen),
                  _softBar(1, 4.2, warningOrange),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _financeStat(
                  label: 'Income',
                  value: '\$48,920',
                  helper: '+12% vs last week',
                  color: successGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _financeStat(
                  label: 'Expense',
                  value: '\$21,680',
                  helper: '-4% vs last week',
                  color: warningOrange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _financeStat({
    required String label,
    required String value,
    required String helper,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: veryDarkPurple,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            helper,
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _companyStatsCard() {
    return _panel(
      title: 'Companies & Branches',
      subtitle: 'Portfolio scale',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _countTile(
                  'Total Companies',
                  '3',
                  Icons.apartment_rounded,
                  deepPurple,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _countTile(
                  'Total Branches',
                  '${branches.length}',
                  Icons.storefront_rounded,
                  vibrantOrange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 108,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFDFCF8), Color(0xFFF1E7DA)],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -8,
                  top: -8,
                  child: Icon(
                    Icons.map_outlined,
                    size: 120,
                    color: veryDarkPurple.withValues(alpha: 0.08),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Branch footprint',
                        style: GoogleFonts.poppins(
                          color: veryDarkPurple,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Harare, Bulawayo, Mutare, Gweru',
                        style: GoogleFonts.inter(
                          color: veryDarkPurple.withValues(alpha: 0.45),
                          fontSize: 12,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          _miniStatDot(vibrantOrange, 'Harare 8.4k'),
                          const SizedBox(width: 8),
                          _miniStatDot(deepPurple, 'Bulawayo 6.2k'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _countTile(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: veryDarkPurple,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.5),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStatDot(Color color, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: veryDarkPurple,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _moduleSection({
    required bool mobile,
    required String title,
    required String subtitle,
    required Color accent,
    required IconData icon,
    required List<String> points,
    bool textured = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(mobile ? 20 : 28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                accent,
                accent == vibrantOrange ? deepPurple : vibrantOrange,
                veryDarkPurple,
              ],
            ),
          ),
          child: Stack(
            children: [
              if (textured)
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Opacity(
                      opacity: 0.18,
                      child: Image.asset(
                        'assets/textures/texture.jpg',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(icon, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: mobile ? 24 : 30,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(color: white80, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (points.isNotEmpty) ...[
          const SizedBox(height: 18),
          if (mobile)
            Column(
              children: points
                  .map(
                    (point) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _panel(
                        title: 'Task',
                        subtitle: point,
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(Icons.check_rounded, color: accent),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            )
          else
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: points
                  .map(
                    (point) => SizedBox(
                      width: 280,
                      child: _panel(
                        title: 'Task',
                        subtitle: point,
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(Icons.check_rounded, color: accent),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ],
    );
  }

  Widget _registerProductsSection(bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _panel(
          title: 'Register Products',
          subtitle:
              'Capture the core catalog information here. Pricing, tax, and receiving details can be completed later on the receive screen.',
          child: LayoutBuilder(
            builder: (context, constraints) {
              final desktop = !mobile && constraints.maxWidth >= 980;

              if (!desktop) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _productIdentitySection(),
                    const SizedBox(height: 14),
                    _productPictureCard(),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: _productIdentitySection()),
                  const SizedBox(width: 14),
                  Expanded(flex: 4, child: _productPictureCard()),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _productIdentitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isDesktopLikePlatform) ...[
          _desktopBarcodeWarningCard(),
          const SizedBox(height: 14),
        ],
        _productIdentityCard(),
        const SizedBox(height: 14),
        _productGeneralInfoFields(),
      ],
    );
  }

  Widget _desktopBarcodeWarningCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E4),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: vibrantOrange.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: vibrantOrange.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: vibrantOrange,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Barcode camera scan works on mobile',
                  style: GoogleFonts.poppins(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'On desktop, tap the barcode field to receive the code from a USB scanner, Bluetooth scanner, or a phone paired to this PC over Bluetooth.',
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

  Widget _productIdentityCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [veryDarkPurple, deepPurple, vibrantOrange],
          ),
          image: const DecorationImage(
            image: AssetImage('assets/textures/texture.jpg'),
            fit: BoxFit.cover,
            opacity: 0.18,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -26,
              top: -18,
              child: Transform.rotate(
                angle: -0.26,
                child: Container(
                  width: 180,
                  height: 86,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -34,
              bottom: -26,
              child: Transform.rotate(
                angle: 0.22,
                child: Container(
                  width: 210,
                  height: 96,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 54,
              bottom: 20,
              child: Transform.rotate(
                angle: -0.18,
                child: Container(
                  width: 90,
                  height: 18,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'General Product Info',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Product identity',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Scan or enter the barcode, choose the category, and save the general catalog details used throughout the app.',
                  style: GoogleFonts.inter(color: white80, height: 1.5),
                ),
                const SizedBox(height: 16),
                _registerActionField(
                  label: 'Barcode',
                  hint: _barcodeFieldHint,
                  icon: Icons.qr_code_scanner_rounded,
                  controller: _barcodeController,
                  onTap: _scanBarcodeWithCamera,
                  suffix: IconButton(
                    onPressed: _enterBarcodeManually,
                    icon: const Icon(
                      Icons.keyboard_rounded,
                      color: Colors.white,
                    ),
                    tooltip: 'Type barcode manually',
                  ),
                  dark: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _productGeneralInfoFields() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1180
            ? 3
            : constraints.maxWidth >= 680
            ? 2
            : 1;
        const spacing = 14.0;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        final fields = [
          _registerTextField(
            label: 'Product name',
            hint: 'Enter product name',
            controller: _productNameController,
            icon: Icons.inventory_2_rounded,
          ),
          _registerTextField(
            label: 'SKU / product code',
            hint: 'Enter internal SKU',
            controller: _skuController,
            icon: Icons.tag_rounded,
          ),
          _registerDropdownField(
            label: 'Category',
            value: _selectedCategory,
            icon: Icons.category_rounded,
            items: _productCategories,
            onChanged: (value) => setState(() => _selectedCategory = value),
          ),
          _registerTextField(
            label: 'Brand',
            hint: 'Enter brand name',
            controller: _brandController,
            icon: Icons.workspace_premium_rounded,
          ),
          _registerTextField(
            label: 'Unit of measure',
            hint: 'e.g. Each, Box, Kg',
            controller: _unitController,
            icon: Icons.straighten_rounded,
          ),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: fields
                  .map((field) => SizedBox(width: itemWidth, child: field))
                  .toList(),
            ),
            const SizedBox(height: 14),
            _registerTextField(
              label: 'Description',
              hint: 'Add product notes, pack size, or catalog details',
              controller: _descriptionController,
              icon: Icons.notes_rounded,
              maxLines: 4,
            ),
          ],
        );
      },
    );
  }

  Widget _productPictureCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F3EC),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: deepPurple.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Product picture',
            style: GoogleFonts.poppins(
              color: veryDarkPurple,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose a product photo from camera or gallery so it looks polished in POS and inventory views.',
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.55),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          _registerActionField(
            label: 'Picture source',
            hint: _pictureFieldHint,
            icon: Icons.photo_camera_back_rounded,
            value: _productPhotoLabel,
            onTap: _pickProductImage,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _imageSourceButton(
                label: _supportsNativeCameraCapture
                    ? 'Use Camera'
                    : (_isDesktopLikePlatform ? 'Desktop Camera' : 'Camera'),
                icon: _supportsNativeCameraCapture
                    ? Icons.camera_alt_rounded
                    : Icons.info_outline_rounded,
                color: deepPurple,
                onTap: _pickProductImageFromCamera,
              ),
              _imageSourceButton(
                label: 'Select From Gallery',
                icon: Icons.photo_library_rounded,
                color: vibrantOrange,
                onTap: _pickProductImageFromGallery,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 176,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: _buildProductPhotoPreview(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _registerTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            color: veryDarkPurple,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          decoration: _registerInputDecoration(
            hint: hint,
            icon: icon,
            accent: deepPurple,
          ),
          style: GoogleFonts.inter(color: veryDarkPurple),
        ),
      ],
    );
  }

  Widget _imageSourceButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _registerDropdownField({
    required String label,
    required String? value,
    required IconData icon,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            color: veryDarkPurple,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: value,
          onChanged: onChanged,
          decoration: _registerInputDecoration(
            hint: 'Select category',
            icon: icon,
            accent: deepPurple,
          ),
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(18),
          items: items
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text(
                    item,
                    style: GoogleFonts.inter(color: veryDarkPurple),
                  ),
                ),
              )
              .toList(),
          style: GoogleFonts.inter(color: veryDarkPurple),
        ),
      ],
    );
  }

  Widget _registerActionField({
    required String label,
    required String hint,
    required IconData icon,
    TextEditingController? controller,
    String? value,
    required VoidCallback onTap,
    Widget? suffix,
    bool dark = false,
  }) {
    final textColor = dark ? Colors.white : veryDarkPurple;
    final hintColor = dark
        ? Colors.white.withValues(alpha: 0.72)
        : veryDarkPurple.withValues(alpha: 0.38);
    final fillColor = dark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white;
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.18)
        : deepPurple.withValues(alpha: 0.14);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            color: textColor,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          initialValue: controller == null ? value : null,
          readOnly: true,
          onTap: onTap,
          style: GoogleFonts.inter(color: textColor),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.inter(color: hintColor),
            prefixIcon: Icon(icon, color: textColor),
            suffixIcon: suffix,
            filled: true,
            fillColor: fillColor,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _registerInputDecoration({
    required String hint,
    required IconData icon,
    required Color accent,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
        color: veryDarkPurple.withValues(alpha: 0.38),
      ),
      prefixIcon: Icon(icon, color: accent),
      filled: true,
      fillColor: const Color(0xFFF8F3EC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: accent.withValues(alpha: 0.16)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: accent.withValues(alpha: 0.45)),
      ),
    );
  }

  Widget _buildProductPhotoPreview() {
    if (_productPhotoBytes != null) {
      return Image.memory(_productPhotoBytes!, fit: BoxFit.cover);
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: deepPurple.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(
            Icons.add_a_photo_rounded,
            color: deepPurple,
            size: 26,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'No product picture selected',
          style: GoogleFonts.inter(
            color: veryDarkPurple,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Use camera or gallery to attach the product image.',
          style: GoogleFonts.inter(
            color: veryDarkPurple.withValues(alpha: 0.45),
          ),
        ),
      ],
    );
  }

  Future<void> _scanBarcodeWithCamera() async {
    if (_isDesktopLikePlatform) {
      await _handleDesktopBarcodeScanRequest();
      return;
    }

    if (!_supportsBarcodeScanning) {
      await _enterBarcodeManually();
      return;
    }

    try {
      final scannedCode = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
      );

      await _applyBarcodeResult(
        scannedCode,
        successMessagePrefix: 'Barcode detected',
      );
    } catch (error, stackTrace) {
      debugPrint('[HomeScreen] Barcode scan failed: $error');
      debugPrintStack(
        label: '[HomeScreen] Barcode scan failed stack trace',
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Scanner could not open. You can type the barcode manually.',
          ),
        ),
      );
      await _enterBarcodeManually();
    }
  }

  Future<void> _handleDesktopBarcodeScanRequest() async {
    try {
      await _bluetoothBridge.refresh();
    } catch (_) {
      // Keep the last known bridge state if refresh is unavailable.
    }

    if (!mounted) return;

    final connectedDeviceName =
        _bridgeState.connectionName ??
        _bridgeState.connectionAddress ??
        'connected scanner';

    if (_bridgeState.isConnected) {
      final shouldWait = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(
              'Waiting for code from $connectedDeviceName',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
            content: Text(
              'Keep the scanner or phone active and scan now. The next barcode received on this PC will be filled into the register form.',
              style: GoogleFonts.inter(height: 1.45),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Wait for code'),
              ),
            ],
          );
        },
      );

      if (shouldWait == true) {
        await _receiveDesktopBarcode();
      }
      return;
    }

    final selection = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            'No scanner connected',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Connect a scanner first in the Barcode section, or type the barcode manually.',
            style: GoogleFonts.inter(height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('manual'),
              child: const Text('Type manually'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('barcode'),
              child: const Text('Open Barcode'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop('wait'),
              child: const Text('Wait anyway'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    if (selection == 'manual') {
      await _enterBarcodeManually();
      return;
    }

    if (selection == 'barcode') {
      select(HomeSection.barcode);
      return;
    }

    if (selection == 'wait') {
      await _receiveDesktopBarcode();
    }
  }

  Future<void> _receiveDesktopBarcode() async {
    try {
      final scannedCode = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => const DesktopBarcodeInputScreen(
            manualEntryResult: barcodeManualEntryResult,
          ),
        ),
      );

      await _applyBarcodeResult(
        scannedCode,
        successMessagePrefix: 'Barcode received',
      );
    } catch (error, stackTrace) {
      debugPrint('[HomeScreen] Desktop barcode input failed: $error');
      debugPrintStack(
        label: '[HomeScreen] Desktop barcode input failed stack trace',
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Desktop scanner input could not open. You can type the barcode manually.',
          ),
        ),
      );
      await _enterBarcodeManually();
    }
  }

  Future<void> _applyBarcodeResult(
    String? scannedCode, {
    required String successMessagePrefix,
  }) async {
    if (!mounted || scannedCode == null) return;

    if (scannedCode == barcodeManualEntryResult) {
      await _enterBarcodeManually();
      return;
    }

    final normalizedCode = scannedCode.trim();
    if (normalizedCode.isEmpty) return;

    setState(() {
      _barcodeController.text = normalizedCode;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$successMessagePrefix: $normalizedCode')),
    );
  }

  Future<void> _pickProductImage() async {
    if (!mounted) return;
    final currentContext = context;
    if (!_supportsNativeCameraCapture) {
      await _pickProductImageFromGallery();
      return;
    }
    final isCompact = MediaQuery.sizeOf(currentContext).width < 720;
    String? choice;

    if (isCompact) {
      choice = await showModalBottomSheet<String>(
        context: currentContext,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 4,
                    width: 44,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ListTile(
                    leading: const Icon(
                      Icons.camera_alt_rounded,
                      color: deepPurple,
                    ),
                    title: const Text('Take photo'),
                    onTap: () => Navigator.pop(sheetContext, 'camera'),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.photo_library_rounded,
                      color: vibrantOrange,
                    ),
                    title: const Text('Choose from gallery'),
                    onTap: () => Navigator.pop(sheetContext, 'gallery'),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
          );
        },
      );
    } else {
      choice = await showDialog<String>(
        context: currentContext,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              'Add product picture',
              style: GoogleFonts.poppins(
                color: veryDarkPurple,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_rounded,
                    color: deepPurple,
                  ),
                  title: const Text('Take photo'),
                  onTap: () => Navigator.pop(dialogContext, 'camera'),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_rounded,
                    color: vibrantOrange,
                  ),
                  title: const Text('Choose from gallery'),
                  onTap: () => Navigator.pop(dialogContext, 'gallery'),
                ),
              ],
            ),
          );
        },
      );
    }

    if (choice == 'camera') {
      await _pickProductImageFromCamera();
    } else if (choice == 'gallery') {
      await _pickProductImageFromGallery();
    }
  }

  Future<void> _pickProductImageFromCamera() async {
    if (!_supportsNativeCameraCapture) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isDesktopLikePlatform
                ? 'Desktop camera is not configured yet. Opening gallery instead.'
                : 'Camera is not available on this device. Opening gallery instead.',
          ),
        ),
      );
      await _pickProductImageFromGallery();
      return;
    }
    await _pickProductImageFromSource(ImageSource.camera);
  }

  Future<void> _pickProductImageFromGallery() async {
    await _pickProductImageFromSource(ImageSource.gallery);
  }

  Future<void> _pickProductImageFromSource(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();

      setState(() {
        _productPhotoBytes = bytes;
        _productPhotoLabel = file.name;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open image picker on this device.'),
        ),
      );
    }
  }

  Future<String?> _promptManualBarcode({String? initialValue}) async {
    final controller = TextEditingController(
      text: initialValue ?? _barcodeController.text,
    );
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Enter barcode',
            style: GoogleFonts.poppins(
              color: veryDarkPurple,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Type or paste barcode',
              hintStyle: GoogleFonts.inter(
                color: veryDarkPurple.withValues(alpha: 0.38),
              ),
              prefixIcon: const Icon(
                Icons.qr_code_scanner_rounded,
                color: deepPurple,
              ),
              filled: true,
              fillColor: const Color(0xFFF8F3EC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: deepPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    controller.dispose();
    if (!mounted || value == null || value.isEmpty) return null;

    return value;
  }

  Future<void> _enterBarcodeManually() async {
    final value = await _promptManualBarcode();
    if (!mounted || value == null || value.isEmpty) return;

    setState(() {
      _barcodeController.text = value;
    });
  }

  Widget _barcodeBridgeSection(bool mobile) {
    final isAndroidBridge =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final isWindowsBridge =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _moduleSection(
          mobile: mobile,
          title: 'Barcode Bridge',
          subtitle: isAndroidBridge
              ? 'Use this phone to connect to a paired Windows PC over Bluetooth and send scanned barcodes.'
              : isWindowsBridge
              ? 'Keep this PC ready for barcode scans sent from the phone over Bluetooth.'
              : 'Bluetooth barcode bridge is available in the Android and Windows builds.',
          accent: vibrantOrange,
          icon: Icons.bluetooth_searching_rounded,
          points: const [],
          textured: true,
        ),
        const SizedBox(height: 18),
        if (isAndroidBridge)
          _mobileBarcodeBridgeCard(mobile)
        else if (isWindowsBridge)
          _desktopBarcodeBridgeCard(mobile)
        else
          _bridgeUnavailableCard(),
      ],
    );
  }

  Widget _mobileBarcodeBridgeCard(bool mobile) {
    final peers = _availableBridgePeers;
    final hasPeers = peers.isNotEmpty;
    final selectedPeer = _selectedBridgePeer;
    final selectedPeerMessage = selectedPeer == null
        ? 'Choose a paired Windows PC to start the connection.'
        : '${selectedPeer.name}\n${selectedPeer.address}\nPaired and ready to connect.';

    return _panel(
      title: 'Phone to PC',
      subtitle:
          'Connect this phone to a paired Windows PC and send live barcode scans over Bluetooth.',
      trailing: TextButton.icon(
        onPressed: _showBluetoothConnectionInstructions,
        icon: const Icon(Icons.help_outline_rounded, size: 18),
        label: const Text('How to connect'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_bridgeState.isSupported) ...[
            _bridgeInfoTile(
              label: 'Restart required',
              value:
                  'This Bluetooth bridge uses native Android code. If you just added it, fully close and reopen the app on the phone and PC instead of using hot reload.',
              accentColor: warningOrange,
            ),
            const SizedBox(height: 12),
          ],
          _bridgeInfoTile(
            label: 'Connection',
            value: _bridgeState.isConnected
                ? 'Connected to ${_bridgeState.connectionName ?? _bridgeState.connectionAddress ?? 'the PC'}'
                : _bridgeState.statusMessage ??
                      'Choose the paired Windows PC, then connect this phone.',
            accentColor: _bridgeState.isConnected
                ? successGreen
                : vibrantOrange,
          ),
          const SizedBox(height: 12),
          _bridgeInfoTile(
            label: 'Selected PC',
            value: selectedPeerMessage,
            accentColor: selectedPeer?.isBonded == true
                ? successGreen
                : deepPurple,
          ),
          const SizedBox(height: 12),
          _bridgeInfoTile(
            label: 'Last sent barcode',
            value: _lastMobileBridgeBarcode ?? 'No barcode has been sent yet.',
            accentColor: deepPurple,
          ),
          if (_bridgeState.lastError != null) ...[
            const SizedBox(height: 12),
            _bridgeInfoTile(
              label: 'Needs attention',
              value: _desktopReceiverErrorMessage(_bridgeState.lastError),
              accentColor: errorRed,
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Paired Windows PC',
            style: GoogleFonts.poppins(
              color: veryDarkPurple,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey<String?>(_selectedBridgeAddress ?? '${peers.length}'),
            initialValue: hasPeers ? _selectedBridgeAddress : null,
            isExpanded: true,
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF7F6FB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
            items: hasPeers
                ? peers
                      .map(
                        (peer) => DropdownMenuItem<String>(
                          value: peer.address,
                          child: Text(
                            '${peer.name} - Paired',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      )
                      .toList(growable: false)
                : const <DropdownMenuItem<String>>[],
            selectedItemBuilder: (context) => peers
                .map(
                  (peer) => Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      peer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(growable: false),
            onChanged: _isRunningBridgeAction
                ? null
                : (value) {
                    setState(() {
                      _selectedBridgeAddress = value;
                    });
                  },
            hint: Text(
              hasPeers
                  ? 'Choose the paired Windows PC'
                  : 'No paired Windows PC found yet',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Only PCs already paired in Bluetooth settings appear here. If the list is empty, pair the phone and PC first, then tap Refresh device list.',
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.6),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isLoadingBridgePeers || _isRunningBridgeAction
                      ? null
                      : () => _refreshBridgePeers(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: deepPurple,
                    side: BorderSide(color: deepPurple.withValues(alpha: 0.22)),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  icon: _isLoadingBridgePeers
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('Refresh device list'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isRunningBridgeAction
                      ? null
                      : _toggleMobileBridgeConnection,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _bridgeState.isConnected
                        ? errorRed
                        : deepPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  icon: Icon(
                    _bridgeState.isConnected
                        ? Icons.link_off_rounded
                        : Icons.bluetooth_connected_rounded,
                  ),
                  label: Text(
                    _bridgeState.isConnected ? 'Disconnect' : 'Connect to PC',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isRunningBridgeAction || !_bridgeState.isConnected
                  ? null
                  : _scanAndSendBarcodeFromPhone,
              style: ElevatedButton.styleFrom(
                backgroundColor: vibrantOrange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('Scan on phone and send to PC'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _desktopBarcodeBridgeCard(bool mobile) {
    return _panel(
      title: 'Desktop receiver',
      subtitle:
          'This PC hosts the Bluetooth barcode service for the mobile app.',
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          TextButton.icon(
            onPressed: _showBluetoothConnectionInstructions,
            icon: const Icon(Icons.help_outline_rounded, size: 18),
            label: const Text('How to connect'),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _bridgeState.isServerRunning
                  ? successGreen.withValues(alpha: 0.12)
                  : vibrantOrange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _bridgeState.isServerRunning ? 'Receiver live' : 'Receiver off',
              style: GoogleFonts.inter(
                color: _bridgeState.isServerRunning
                    ? successGreen
                    : vibrantOrange,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_bridgeState.isSupported) ...[
            _bridgeInfoTile(
              label: 'Restart required',
              value:
                  'This Bluetooth bridge uses native Windows code. Fully close and reopen the Windows app after these changes instead of using hot reload.',
              accentColor: warningOrange,
            ),
            const SizedBox(height: 12),
          ],
          _bridgeInfoTile(
            label: 'PC status',
            value:
                _bridgeState.statusMessage ??
                'Start the receiver, then connect from the mobile Barcode page.',
            accentColor: _bridgeState.isConnected
                ? successGreen
                : _bridgeState.isServerRunning
                ? deepPurple
                : vibrantOrange,
          ),
          const SizedBox(height: 12),
          _bridgeInfoTile(
            label: 'This PC',
            value: _bridgeState.localDeviceName ?? 'Windows PC',
            accentColor: deepPurple,
          ),
          const SizedBox(height: 12),
          _bridgeInfoTile(
            label: 'Bluetooth address',
            value:
                _bridgeState.localDeviceAddress ??
                'The address appears after the desktop receiver starts.',
            accentColor: vibrantOrange,
          ),
          const SizedBox(height: 12),
          _bridgeInfoTile(
            label: 'Service UUID',
            value:
                _bridgeState.serviceUuid ?? 'Bluetooth service not ready yet.',
            accentColor: deepPurple,
          ),
          const SizedBox(height: 12),
          _bridgeInfoTile(
            label: 'Latest barcode from phone',
            value:
                _lastDesktopBridgeBarcode ??
                'No barcode has arrived from the phone yet.',
            accentColor: successGreen,
          ),
          if (_bridgeState.lastError != null) ...[
            const SizedBox(height: 12),
            _bridgeInfoTile(
              label: 'Needs attention',
              value: _bridgeState.lastError!,
              accentColor: errorRed,
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Pair the phone with this PC in Windows Bluetooth settings first. After that, open the mobile Barcode page, choose this PC, connect, and scan.',
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.65),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isRunningBridgeAction
                      ? null
                      : _toggleDesktopBridgeServer,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _bridgeState.isServerRunning
                        ? errorRed
                        : deepPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  icon: Icon(
                    _bridgeState.isServerRunning
                        ? Icons.stop_circle_outlined
                        : Icons.play_circle_outline_rounded,
                  ),
                  label: Text(
                    _bridgeState.isServerRunning
                        ? 'Stop receiver'
                        : 'Start receiver',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bridgeUnavailableCard() {
    return _panel(
      title: 'Bridge unavailable',
      subtitle: 'This feature is currently built for Android and Windows only.',
      child: Text(
        'Open the Android app to scan and send, and open the Windows app to receive the barcode over Bluetooth.',
        style: GoogleFonts.inter(
          color: veryDarkPurple.withValues(alpha: 0.65),
          height: 1.45,
        ),
      ),
    );
  }

  Widget _bridgeInfoTile({
    required String label,
    required String value,
    required Color accentColor,
  }) {
    return Container(
      width: double.infinity,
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

  Widget _stockOverview(bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _moduleSection(
          mobile: mobile,
          title: 'Stock Overview',
          subtitle:
              'Monitor stock health across your product catalog and react faster when movement changes.',
          accent: deepPurple,
          icon: Icons.query_stats_rounded,
          points: const [
            'See fast-moving and slow-moving items',
            'Watch low stock counts',
            'Compare stock against invoices',
            'Prepare branch transfers faster',
          ],
        ),
        const SizedBox(height: 18),
        if (mobile) ...[
          _inventoryCard(),
          const SizedBox(height: 14),
          _analyticsCard(mobile: mobile),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: _inventoryCard()),
              const SizedBox(width: 14),
              Expanded(child: _analyticsCard(mobile: mobile)),
            ],
          ),
      ],
    );
  }

  Widget _branchesSection(bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _moduleSection(
          mobile: mobile,
          title: 'Branches',
          subtitle: 'All branch locations and live sales totals',
          accent: deepPurple,
          icon: Icons.storefront_rounded,
          points: const [
            'Compare sales across every branch',
            'See which outlets need stock',
            'Track regional performance quickly',
            'Open any branch for a drill-down',
          ],
        ),
        const SizedBox(height: 18),
        if (mobile) ...[
          _branchesCard(),
          const SizedBox(height: 14),
          _companyStatsCard(),
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _branchesCard()),
              const SizedBox(width: 14),
              Expanded(flex: 4, child: _companyStatsCard()),
            ],
          ),
        ],
      ],
    );
  }

  Widget _businessesSection(bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _moduleSection(
          mobile: mobile,
          title: 'Businesses',
          subtitle: 'Group branches under each business entity',
          accent: vibrantOrange,
          icon: Icons.apartment_rounded,
          points: const [
            'See company-wide sales totals',
            'Count branches per business',
            'Review operating categories',
            'Drill into company performance',
          ],
        ),
        const SizedBox(height: 18),
        _businessesCard(),
      ],
    );
  }

  Widget _reportsSection(bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _moduleSection(
          mobile: mobile,
          title: 'Reports',
          subtitle: 'Sales, inventory, finance, and branch reporting',
          accent: successGreen,
          icon: Icons.bar_chart_rounded,
          points: const [
            'Daily sales and cash-up report',
            'Inventory aging and expiring stock',
            'Branch leaderboard by sales',
            'Income, expense, and margin tracking',
          ],
        ),
        const SizedBox(height: 18),
        _reportsCard(),
      ],
    );
  }

  Widget _financeSection(
    bool mobile, {
    required String title,
    required String subtitle,
    required Color accent,
    required IconData icon,
    required String value,
    required String secondaryValue,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _moduleSection(
          mobile: mobile,
          title: title,
          subtitle: subtitle,
          accent: accent,
          icon: icon,
          points: const [
            'Review branch level movement',
            'Spot variances faster',
            'Monitor cash flow daily',
            'Share figures with the team',
          ],
        ),
        const SizedBox(height: 18),
        _financeOverviewCard(
          title: title,
          value: value,
          secondaryValue: secondaryValue,
          accent: accent,
          mobile: mobile,
        ),
      ],
    );
  }

  Widget _businessesCard() {
    return _panel(
      title: 'Businesses',
      subtitle: 'Business entities and branch counts',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: vibrantOrange.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '${businesses.length} companies',
          style: GoogleFonts.inter(
            color: vibrantOrange,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
      child: Column(
        children: businesses
            .map(
              (business) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F0E8),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: deepPurple.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.apartment_rounded,
                          color: deepPurple,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              business.name,
                              style: GoogleFonts.inter(
                                color: veryDarkPurple,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              business.category,
                              style: GoogleFonts.inter(
                                color: veryDarkPurple.withValues(alpha: 0.42),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${business.branches}',
                            style: GoogleFonts.poppins(
                              color: veryDarkPurple,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Branches',
                            style: GoogleFonts.inter(
                              color: veryDarkPurple.withValues(alpha: 0.42),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: vibrantOrange.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          business.sales,
                          style: GoogleFonts.inter(
                            color: vibrantOrange,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _reportsCard() {
    final reports = const [
      (
        'Daily sales report',
        'POS revenue, discounts, and returns',
        vibrantOrange,
      ),
      (
        'Stock aging report',
        'Items expiring soon and slow movers',
        warningOrange,
      ),
      ('Branch performance', 'Compare branch sales and growth', deepPurple),
      ('Finance summary', 'Income, expense, and net margin', successGreen),
    ];

    return _panel(
      title: 'Reports',
      subtitle: 'Ready-to-share operational reports',
      child: Column(
        children: reports
            .map(
              (report) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F0E8),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: (report.$3).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.description_rounded,
                          color: report.$3,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              report.$1,
                              style: GoogleFonts.inter(
                                color: veryDarkPurple,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              report.$2,
                              style: GoogleFonts.inter(
                                color: veryDarkPurple.withValues(alpha: 0.42),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _financeOverviewCard({
    required String title,
    required String value,
    required String secondaryValue,
    required Color accent,
    required bool mobile,
  }) {
    return _panel(
      title: title,
      subtitle: 'Branch-level cash flow',
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    color: veryDarkPurple,
                    fontSize: mobile ? 26 : 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  secondaryValue,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.45),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _financeStat(
                  label: 'Collected',
                  value: '\$32,400',
                  helper: 'Through POS and bank',
                  color: successGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _financeStat(
                  label: 'Spent',
                  value: '\$14,760',
                  helper: 'Stock and operations',
                  color: warningOrange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _inventoryCard() {
    return _panel(
      title: 'Inventory Snapshot',
      subtitle: 'Current quantities and movement',
      child: Column(
        children: const [
          _InventoryRow(
            name: 'Cooking Oil 2L',
            sku: 'PRD-201',
            qty: '124',
            change: '+18',
          ),
          _InventoryRow(
            name: 'Sugar 1kg',
            sku: 'PRD-305',
            qty: '82',
            change: '-6',
          ),
          _InventoryRow(
            name: 'Rice 10kg',
            sku: 'PRD-402',
            qty: '64',
            change: '+9',
          ),
          _InventoryRow(
            name: 'Bath Soap',
            sku: 'PRD-118',
            qty: '214',
            change: '+31',
          ),
        ],
      ),
    );
  }

  Widget _panel({
    required String title,
    String? subtitle,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0E000000),
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        color: veryDarkPurple,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: GoogleFonts.inter(
                          color: veryDarkPurple.withValues(alpha: 0.45),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          width: 56,
          height: 56,
          child: Icon(icon, color: veryDarkPurple),
        ),
      ),
    );
  }

  static BarChartGroupData _softBar(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          width: 22,
          borderRadius: BorderRadius.circular(999),
          color: color,
        ),
      ],
    );
  }

  static String _formatUsd(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      buffer.write(digits[index]);
      final remaining = digits.length - index - 1;
      if (remaining > 0 && remaining % 3 == 0) {
        buffer.write(',');
      }
    }
    return '\$${buffer.toString()}';
  }
}

class _InventoryRow extends StatelessWidget {
  const _InventoryRow({
    required this.name,
    required this.sku,
    required this.qty,
    required this.change,
  });

  final String name;
  final String sku;
  final String qty;
  final String change;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF6F0E8),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: deepPurple.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.inventory_rounded, color: deepPurple),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.inter(
                      color: veryDarkPurple,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sku,
                    style: GoogleFonts.inter(
                      color: veryDarkPurple.withValues(alpha: 0.4),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  qty,
                  style: GoogleFonts.poppins(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  change,
                  style: GoogleFonts.inter(
                    color: change.startsWith('-') ? errorRed : successGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
