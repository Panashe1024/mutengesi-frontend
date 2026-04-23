import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:table_calendar/table_calendar.dart';

import '../constants/api_constants.dart';
import '../constants/colors.dart';
import '../models/product_catalog_models.dart';
import '../services/auth_service.dart';
import '../services/auth_storage.dart';
import '../services/bluetooth_barcode_bridge_service.dart';
import '../services/product_catalog_service.dart';
import '../services/scan_sound_service.dart';
import '../widgets/app_texture_overlay.dart';
import 'barcode_scanner_screen.dart';
import 'desktop_barcode_input_screen.dart';
import 'login/login.dart';
import 'product_camera_capture_screen.dart';
import 'product_image_focus_crop_screen.dart';

enum HomeSection {
  overview,
  receive,
  register,
  products,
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
    this.reference,
  });

  final String name;
  final String business;
  final String totalSales;
  final String region;
  final Color color;
  final String? reference;
}

class _MapBranchPoint {
  const _MapBranchPoint({
    required this.name,
    required this.city,
    required this.position,
    required this.color,
  });

  final String name;
  final String city;
  final LatLng position;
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
    required this.date,
    required this.time,
    required this.title,
    required this.place,
    required this.color,
  });

  final DateTime date;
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
  static const LatLng _campaignMapCenter = LatLng(-19.0, 30.0);
  static const double _campaignMapZoom = 5.8;
  static const Duration _productsLiveRefreshInterval = Duration(seconds: 2);

  HomeSection section = HomeSection.overview;
  bool productsOpen = false;
  bool? collapsedOverride;
  bool loggingOut = false;
  String salesWindow = 'Today';
  String currentBranch = 'Harare CBD';
  bool salesAnalysisHover = false;
  late DateTime _selectedCalendarDate;
  late DateTime _calendarMonth;
  late final List<_CalendarEventData> calendarEvents;
  final ImagePicker _imagePicker = ImagePicker();
  final MapController _campaignMapController = MapController();
  final ProductCatalogService _productCatalogService = ProductCatalogService();
  final BluetoothBarcodeBridgeService _bluetoothBridge =
      BluetoothBarcodeBridgeService.instance;
  final TextEditingController _productNameController = TextEditingController();
  final TextEditingController _barcodeController = TextEditingController();
  final TextEditingController _skuController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _brandController = TextEditingController();
  final TextEditingController _unitController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _productSearchController =
      TextEditingController();
  final ScrollController _productsHorizontalScrollController =
      ScrollController();
  StreamSubscription<BluetoothBridgeState>? _bridgeStateSubscription;
  StreamSubscription<String>? _bridgeBarcodeSubscription;
  Timer? _productsLiveRefreshTimer;
  Uint8List? _productPhotoBytes;
  String? _productPhotoLabel;
  String? _productPhotoFileName;
  ProductBranchOption? _selectedProductBranch;
  ProductLookupOption? _selectedCategoryOption;
  ProductLookupOption? _selectedBrandOption;
  ProductLookupOption? _selectedUnitOption;
  BluetoothBridgeState _bridgeState = BluetoothBridgeState.unsupported();
  List<BluetoothBridgePeer> _bridgePeers = const <BluetoothBridgePeer>[];
  List<ProductBranchOption> _productBranchOptions =
      const <ProductBranchOption>[];
  List<ProductLookupOption> _categoryOptions = const <ProductLookupOption>[];
  List<ProductLookupOption> _brandOptions = const <ProductLookupOption>[];
  List<ProductLookupOption> _unitOptions = const <ProductLookupOption>[];
  List<ProductCatalogProduct> _products = const <ProductCatalogProduct>[];
  Map<String, List<String>> _productFieldErrors =
      const <String, List<String>>{};
  bool _isLoadingBridgePeers = false;
  bool _isLoadingProductContext = false;
  bool _isLoadingProductLookups = false;
  bool _isSubmittingProduct = false;
  bool _isCreatingCategory = false;
  bool _isCreatingBrand = false;
  bool _isCreatingUnit = false;
  bool _isLoadingProducts = false;
  bool _isRefreshingProductsInBackground = false;
  bool _isRunningBridgeAction = false;
  int _productsLoadRequestId = 0;
  int _productsImageRefreshToken = 0;
  int _productsPage = 0;
  int? _productsPageSizeOverride;
  String _productsSortKey = 'name';
  bool _productsSortAscending = true;
  String? _productsError;
  String? _selectedBridgeAddress;
  String? _lastMobileBridgeBarcode;
  String? _lastDesktopBridgeBarcode;
  bool _scanSoundEnabled = true;
  ScanSoundType _scanSoundType = ScanSoundType.click;
  bool _isLoadingScanSoundSettings = true;
  bool _isSavingScanSoundSettings = false;
  bool _showAllMapLabels = false;
  String? _hoveredMapPointName;
  bool _isDraggingCampaignMap = false;
  DateTime? _hoveredCalendarDate;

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

  final branchMapPoints = const [
    _MapBranchPoint(
      name: 'Harare CBD',
      city: 'Harare',
      position: LatLng(-17.8292, 31.0522),
      color: vibrantOrange,
    ),
    _MapBranchPoint(
      name: 'Bulawayo Main',
      city: 'Bulawayo',
      position: LatLng(-20.1325, 28.6265),
      color: deepPurple,
    ),
    _MapBranchPoint(
      name: 'Mutare East',
      city: 'Mutare',
      position: LatLng(-18.9707, 32.6709),
      color: successGreen,
    ),
    _MapBranchPoint(
      name: 'Gweru Central',
      city: 'Gweru',
      position: LatLng(-19.4553, 29.8170),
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
    final today = DateUtils.dateOnly(DateTime.now());
    _selectedCalendarDate = today;
    _calendarMonth = DateTime(today.year, today.month);
    calendarEvents = [
      _CalendarEventData(
        date: today,
        time: '09:00 AM',
        title: 'Cash-up and POS audit',
        place: 'Harare CBD',
        color: deepPurple,
      ),
      _CalendarEventData(
        date: today.add(const Duration(days: 1)),
        time: '11:00 AM',
        title: 'Supplier dispatch review',
        place: 'Bulawayo Main',
        color: warningOrange,
      ),
      _CalendarEventData(
        date: today.add(const Duration(days: 3)),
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
    unawaited(_initializeProductRegister());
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
    if (next == HomeSection.products) {
      _startProductsLiveRefresh();
      unawaited(_loadProductsForActiveBranch());
    } else {
      _stopProductsLiveRefresh();
    }
    if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _startProductsLiveRefresh() {
    if (_productsLiveRefreshTimer != null) return;
    _productsLiveRefreshTimer = Timer.periodic(_productsLiveRefreshInterval, (
      _,
    ) {
      if (!mounted || section != HomeSection.products) return;
      unawaited(
        _loadProductsForActiveBranch(showLoading: false, resetPage: false),
      );
    });
  }

  void _stopProductsLiveRefresh() {
    _productsLiveRefreshTimer?.cancel();
    _productsLiveRefreshTimer = null;
  }

  void _ensureProductsLiveRefresh() {
    if (_productsLiveRefreshTimer != null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          section != HomeSection.products ||
          _productsLiveRefreshTimer != null) {
        return;
      }
      _startProductsLiveRefresh();
      unawaited(
        _loadProductsForActiveBranch(showLoading: false, resetPage: false),
      );
    });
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
        section == HomeSection.products ||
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

  bool get _supportsFocusedProductCamera {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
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
      ? (_supportsFocusedProductCamera
            ? 'Tap to use the focus camera or gallery'
            : 'Tap to choose camera or gallery')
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
        _productFieldErrors = _withoutProductErrors(const ['barcode']);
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

  Future<void> _showProductActionDialog({
    required String title,
    required String message,
    bool success = true,
  }) async {
    if (!mounted || message.trim().isEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogContext) {
        final accent = success ? successGreen : warningOrange;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  success
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.68),
              height: 1.45,
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: deepPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'OK',
                style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  List<_BranchData> get _branchMenuItems {
    if (_productBranchOptions.isEmpty) {
      return branches;
    }

    return List<_BranchData>.generate(_productBranchOptions.length, (index) {
      final branch = _productBranchOptions[index];
      return _BranchData(
        name: branch.name,
        business: branch.businessName?.trim().isNotEmpty == true
            ? branch.businessName!.trim()
            : 'Branch #${branch.id}',
        totalSales: '',
        region: '',
        color: _branchAccentForIndex(index),
        reference: branch.branchReference,
      );
    });
  }

  bool get _isCreatingAnyProductLookup =>
      _isCreatingCategory || _isCreatingBrand || _isCreatingUnit;

  Color _branchAccentForIndex(int index) {
    const palette = <Color>[
      vibrantOrange,
      deepPurple,
      successGreen,
      warningOrange,
    ];
    return palette[index % palette.length];
  }

  ProductBranchOption? _findProductBranchByReferenceOrName(String value) {
    final normalized = value.trim().toLowerCase();
    for (final branch in _productBranchOptions) {
      final branchReference = branch.branchReference?.trim().toLowerCase();
      if (branchReference != null &&
          branchReference.isNotEmpty &&
          branchReference == normalized) {
        return branch;
      }
      if (branch.name.trim().toLowerCase() == normalized) {
        return branch;
      }
    }
    return null;
  }

  Future<ProductBranchOption> _resolveInitialProductBranch(
    List<ProductBranchOption> branches,
  ) async {
    final activeBranchReference = (await AuthStorage.getActiveBranchReference())
        ?.toLowerCase();
    if (activeBranchReference != null && activeBranchReference.isNotEmpty) {
      for (final branch in branches) {
        if (branch.branchReference?.trim().toLowerCase() ==
            activeBranchReference) {
          return branch;
        }
      }
    }

    final activeBranchId = await AuthStorage.getActiveBranchId();
    if (activeBranchId != null) {
      for (final branch in branches) {
        if (branch.id == activeBranchId) {
          return branch;
        }
      }
    }

    final normalizedCurrent = currentBranch.trim().toLowerCase();
    ProductBranchOption? currentMatch;
    for (final branch in branches) {
      if (branch.name.trim().toLowerCase() == normalizedCurrent) {
        currentMatch = branch;
        break;
      }
    }
    return currentMatch ?? branches.first;
  }

  Future<void> _initializeProductRegister() async {
    setState(() {
      _isLoadingProductContext = true;
    });

    final branchResult = await _productCatalogService.fetchBranches();
    if (!mounted) return;

    final branchOptions = branchResult.data ?? const <ProductBranchOption>[];
    if (!branchResult.success || branchOptions.isEmpty) {
      setState(() {
        _productBranchOptions = const <ProductBranchOption>[];
        _selectedProductBranch = null;
        _categoryOptions = const <ProductLookupOption>[];
        _brandOptions = const <ProductLookupOption>[];
        _unitOptions = const <ProductLookupOption>[];
        _isLoadingProductContext = false;
      });
      return;
    }

    final initialBranch = await _resolveInitialProductBranch(branchOptions);
    setState(() {
      _productBranchOptions = branchOptions;
      _selectedProductBranch = initialBranch;
      currentBranch = initialBranch.name;
      _productFieldErrors = _withoutProductErrors(const [
        'branch_id',
        'branch_reference',
      ]);
    });

    await _saveActiveProductBranch(initialBranch);
    await _loadProductLookupsForBranch(
      branch: initialBranch,
      clearSelections: true,
    );
    if (!mounted) return;

    setState(() {
      _isLoadingProductContext = false;
    });

    if (section == HomeSection.products) {
      _startProductsLiveRefresh();
      unawaited(_loadProductsForActiveBranch());
    }
  }

  Future<void> _loadProductLookupsForBranch({
    ProductBranchOption? branch,
    bool clearSelections = false,
  }) async {
    final activeBranch = branch ?? _selectedProductBranch;
    if (activeBranch == null) return;

    setState(() {
      _isLoadingProductLookups = true;
      _productFieldErrors = _withoutProductErrors(const [
        'category_id',
        'brand_id',
        'unit_id',
        'branch_id',
        'branch_reference',
      ]);
      if (clearSelections) {
        _clearLookupSelections();
      }
    });

    final results = await Future.wait<dynamic>([
      _productCatalogService.fetchCategories(
        branchReference: activeBranch.branchReference,
      ),
      _productCatalogService.fetchBrands(
        branchReference: activeBranch.branchReference,
      ),
      _productCatalogService.fetchUnits(
        branchReference: activeBranch.branchReference,
      ),
    ]);
    if (!mounted) return;

    final categoryResult =
        results[0] as ProductApiResult<List<ProductLookupOption>>;
    final brandResult =
        results[1] as ProductApiResult<List<ProductLookupOption>>;
    final unitResult =
        results[2] as ProductApiResult<List<ProductLookupOption>>;

    final nextCategory = _matchLookupById(
      _selectedCategoryOption?.id,
      categoryResult.data ?? const <ProductLookupOption>[],
    );
    final nextBrand = _matchLookupById(
      _selectedBrandOption?.id,
      brandResult.data ?? const <ProductLookupOption>[],
    );
    final nextUnit = _matchLookupById(
      _selectedUnitOption?.id,
      unitResult.data ?? const <ProductLookupOption>[],
    );

    final failedMessages = <String>[
      if (!categoryResult.success) categoryResult.message,
      if (!brandResult.success) brandResult.message,
      if (!unitResult.success) unitResult.message,
    ].where((message) => message.trim().isNotEmpty).toList();

    setState(() {
      _categoryOptions = categoryResult.data ?? const <ProductLookupOption>[];
      _brandOptions = brandResult.data ?? const <ProductLookupOption>[];
      _unitOptions = unitResult.data ?? const <ProductLookupOption>[];
      _selectedCategoryOption = nextCategory;
      _selectedBrandOption = nextBrand;
      _selectedUnitOption = nextUnit;
      _categoryController.text = nextCategory?.displayLabel ?? '';
      _brandController.text = nextBrand?.displayLabel ?? '';
      _unitController.text = nextUnit?.displayLabel ?? '';
      _isLoadingProductLookups = false;
    });

    if (failedMessages.isNotEmpty) {
      _showTransientMessage(failedMessages.join('\n'));
    }
  }

  Future<void> _loadProductsForActiveBranch({
    String? search,
    bool showLoading = true,
    bool resetPage = true,
  }) async {
    if (!showLoading &&
        (_isLoadingProducts || _isRefreshingProductsInBackground)) {
      return;
    }

    final branch = _selectedProductBranch;
    final branchReference = branch?.branchReference?.trim();
    if (branchReference == null || branchReference.isEmpty) {
      if (_isLoadingProductContext) return;
      setState(() {
        _products = const <ProductCatalogProduct>[];
        _productsError = 'A valid branch reference is required.';
        _isLoadingProducts = false;
        _productsPage = 0;
      });
      return;
    }

    final requestId = ++_productsLoadRequestId;
    if (showLoading) {
      setState(() {
        _isLoadingProducts = true;
        _productsError = null;
      });
    } else {
      _isRefreshingProductsInBackground = true;
    }

    final result = await _productCatalogService.fetchProducts(
      branchReference: branchReference,
      search: search,
      cacheBust: true,
    );
    if (!mounted || requestId != _productsLoadRequestId) {
      if (!showLoading) {
        _isRefreshingProductsInBackground = false;
      }
      return;
    }

    final nextProducts = result.data ?? const <ProductCatalogProduct>[];
    final productsChanged =
        _productListSignature(_products) != _productListSignature(nextProducts);

    setState(() {
      if (showLoading) {
        _isLoadingProducts = false;
      } else {
        _isRefreshingProductsInBackground = false;
      }
      if (result.success) {
        if (productsChanged) {
          _productsImageRefreshToken++;
        }
        _products = nextProducts;
        _productsError = null;
        if (resetPage) {
          _productsPage = 0;
        }
      } else if (showLoading) {
        _products = nextProducts;
        _productsError = result.message;
        if (resetPage) {
          _productsPage = 0;
        }
      }
    });
  }

  String _productListSignature(List<ProductCatalogProduct> products) {
    return products
        .map(
          (product) => [
            product.id,
            product.name,
            product.sku,
            product.barcode,
            product.categoryName,
            product.brandName,
            product.unitName,
            product.description,
            product.imageUrl,
            product.imagePath,
            product.isActive,
          ].join('|'),
        )
        .join('\n');
  }

  ProductLookupOption? _matchLookupById(
    int? id,
    List<ProductLookupOption> options,
  ) {
    if (id == null) return null;
    for (final option in options) {
      if (option.id == id) {
        return option;
      }
    }
    return null;
  }

  void _clearLookupSelections() {
    _selectedCategoryOption = null;
    _selectedBrandOption = null;
    _selectedUnitOption = null;
    _categoryController.clear();
    _brandController.clear();
    _unitController.clear();
  }

  Map<String, List<String>> _withoutProductErrors(Iterable<String> keys) {
    if (_productFieldErrors.isEmpty) {
      return const <String, List<String>>{};
    }

    final next = <String, List<String>>{};
    for (final entry in _productFieldErrors.entries) {
      if (!keys.contains(entry.key)) {
        next[entry.key] = List<String>.from(entry.value);
      }
    }
    return next;
  }

  void _clearProductFieldError(String key) {
    if (!_productFieldErrors.containsKey(key)) return;
    setState(() {
      _productFieldErrors = _withoutProductErrors(<String>[key]);
    });
  }

  String? _productErrorText(String key) {
    final errors = _productFieldErrors[key];
    if (errors == null || errors.isEmpty) return null;
    return errors.first;
  }

  String? get _branchContextErrorText {
    return _productErrorText('branch_reference') ??
        _productErrorText('branch_id');
  }

  void _clearProductInputFields({bool clearLookups = true}) {
    _productNameController.clear();
    _barcodeController.clear();
    _skuController.clear();
    _descriptionController.clear();
    _productPhotoBytes = null;
    _productPhotoLabel = null;
    _productPhotoFileName = null;
    if (clearLookups) {
      _clearLookupSelections();
    }
  }

  void _resetProductRegisterForm() {
    setState(() {
      _clearProductInputFields(clearLookups: true);
      _productFieldErrors = const <String, List<String>>{};
    });
  }

  Future<void> _saveActiveProductBranch(ProductBranchOption branch) async {
    final branchReference = branch.branchReference?.trim();
    if (branchReference == null || branchReference.isEmpty) return;

    await AuthStorage.saveActiveBranch(
      branchReference: branchReference,
      branchId: branch.id,
      branch: branch.toJson(),
    );
  }

  Future<void> _handleProductBranchSelection(ProductBranchOption branch) async {
    if (_selectedProductBranch?.id == branch.id) return;

    setState(() {
      _selectedProductBranch = branch;
      currentBranch = branch.name;
      _clearProductInputFields(clearLookups: true);
      _productFieldErrors = _withoutProductErrors(const [
        'branch_id',
        'branch_reference',
        'category_id',
        'brand_id',
        'unit_id',
      ]);
    });

    await _saveActiveProductBranch(branch);
    await _loadProductLookupsForBranch(branch: branch, clearSelections: true);
    if (section == HomeSection.products) {
      unawaited(_loadProductsForActiveBranch());
    }
  }

  Future<void> _pickProductBranch() async {
    if (_isLoadingProductContext || _productBranchOptions.isEmpty) {
      _showTransientMessage(
        _isLoadingProductContext
            ? 'Branches are still loading.'
            : 'No branches are available for this account.',
      );
      return;
    }

    final selectedBranch =
        await _showSelectableOptionSheet<ProductBranchOption>(
          searchHint: 'Search branch',
          options: _productBranchOptions,
          currentValue: _selectedProductBranch?.displayLabel ?? '',
          enableSearch: false,
          itemLabelBuilder: (branch) => branch.displayLabel,
          itemSearchLabelBuilder: (branch) => branch.displayLabel,
        );

    if (selectedBranch == null) return;
    await _handleProductBranchSelection(selectedBranch);
  }

  Future<void> _submitProduct() async {
    final branch = _selectedProductBranch;
    final category = _selectedCategoryOption;
    final unit = _selectedUnitOption;
    final name = _productNameController.text.trim();
    final barcode = _barcodeController.text.trim();
    final sku = _skuController.text.trim();
    final description = _descriptionController.text.trim();

    final localErrors = <String, List<String>>{};
    if (branch == null) {
      localErrors['branch_reference'] = <String>['Select a branch.'];
    }
    if (name.isEmpty) {
      localErrors['name'] = <String>['Enter a product name.'];
    }
    if (category == null) {
      localErrors['category_id'] = <String>['Select a category.'];
    }
    if (unit == null) {
      localErrors['unit_id'] = <String>['Select a unit of measure.'];
    }

    if (localErrors.isNotEmpty) {
      setState(() {
        _productFieldErrors = localErrors;
      });
      return;
    }

    setState(() {
      _isSubmittingProduct = true;
      _productFieldErrors = const <String, List<String>>{};
    });

    final result = await _productCatalogService.createProduct(
      branchReference: branch!.branchReference,
      categoryId: category!.id,
      unitId: unit!.id,
      brandId: _selectedBrandOption?.id,
      name: name,
      sku: sku.isEmpty ? null : sku,
      barcode: barcode.isEmpty ? null : barcode,
      description: description.isEmpty ? null : description,
      imageBytes: _productPhotoBytes,
      imageFileName: _productPhotoFileName,
    );
    if (!mounted) return;

    if (result.success && result.data != null) {
      setState(() {
        _isSubmittingProduct = false;
        _clearProductInputFields(clearLookups: true);
      });
      await _showProductActionDialog(
        title: 'Product added successfully',
        message: result.message,
      );
      return;
    }

    setState(() {
      _isSubmittingProduct = false;
      _productFieldErrors = result.errors;
    });
    _showTransientMessage(result.message);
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

  void _zoomCampaignMap(double delta) {
    final camera = _campaignMapController.camera;
    final targetZoom = (camera.zoom + delta).clamp(4.0, 18.0).toDouble();
    _campaignMapController.move(camera.center, targetZoom);
  }

  void _resetCampaignMap() {
    _campaignMapController.move(_campaignMapCenter, _campaignMapZoom);
    setState(() {
      _hoveredMapPointName = null;
      _showAllMapLabels = false;
    });
  }

  List<_CalendarEventData> _eventsForDate(DateTime date) {
    final selectedDate = DateUtils.dateOnly(date);
    final events = calendarEvents
        .where((event) => DateUtils.isSameDay(event.date, selectedDate))
        .toList();
    events.sort((a, b) => _timeIndex(a.time).compareTo(_timeIndex(b.time)));
    return events;
  }

  int _eventCountForDate(DateTime date) => _eventsForDate(date).length;

  int _timeIndex(String time) {
    const times = ['09:00 AM', '11:00 AM', '02:00 PM', '04:00 PM'];
    final index = times.indexOf(time);
    return index >= 0 ? index : times.length;
  }

  // ignore: unused_element
  DateTime _calendarGridStart() {
    final firstOfMonth = DateTime(_calendarMonth.year, _calendarMonth.month);
    final daysFromSunday = firstOfMonth.weekday % 7;
    return DateUtils.dateOnly(
      firstOfMonth.subtract(Duration(days: daysFromSunday)),
    );
  }

  String _calendarMonthLabel(DateTime date) {
    const monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${monthNames[date.month - 1]} ${date.year}';
  }

  String _calendarShortDateLabel(DateTime date) {
    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${weekdays[date.weekday % 7]}, ${date.day} ${months[date.month - 1]}';
  }

  String _calendarLongDateLabel(DateTime date) {
    const weekdays = [
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[date.weekday % 7]}, ${months[date.month - 1]} ${date.day}';
  }

  void _jumpToCalendarDate(DateTime date) {
    final normalized = DateUtils.dateOnly(date);
    setState(() {
      _selectedCalendarDate = normalized;
      _calendarMonth = DateTime(normalized.year, normalized.month);
      _hoveredCalendarDate = null;
    });
  }

  Future<void> _pickFutureCalendarDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final lastDay = DateTime(today.year + 5, 12, 31);
    final initialDate = _selectedCalendarDate.isBefore(today)
        ? today
        : _selectedCalendarDate;
    DateTime focusedDay = DateTime(initialDate.year, initialDate.month);
    DateTime pickedDay = initialDate;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final previewEvents = _eventsForDate(pickedDay);
            final previewEvent = previewEvents.isEmpty
                ? null
                : previewEvents.first;
            final canGoPrevious =
                focusedDay.year > today.year || focusedDay.month > today.month;

            void selectDate(DateTime date) {
              final normalized = DateUtils.dateOnly(date);
              setSheetState(() {
                pickedDay = normalized;
                focusedDay = DateTime(normalized.year, normalized.month);
              });
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
              child: SafeArea(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF161D29),
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x26000000),
                        blurRadius: 30,
                        offset: Offset(0, 16),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 48,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pick Future Date',
                                    style: GoogleFonts.spaceGrotesk(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Choose a day, then use it for your next event.',
                                    style: GoogleFonts.inter(
                                      color: Colors.white.withValues(
                                        alpha: 0.62,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              icon: Icon(
                                Icons.close_rounded,
                                color: Colors.white.withValues(alpha: 0.82),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _calendarShortcutChip(
                              label: 'Tomorrow',
                              selected: DateUtils.isSameDay(
                                pickedDay,
                                today.add(const Duration(days: 1)),
                              ),
                              dark: true,
                              onTap: () => selectDate(
                                today.add(const Duration(days: 1)),
                              ),
                            ),
                            _calendarShortcutChip(
                              label: 'Next 7 days',
                              selected: DateUtils.isSameDay(
                                pickedDay,
                                today.add(const Duration(days: 7)),
                              ),
                              dark: true,
                              onTap: () => selectDate(
                                today.add(const Duration(days: 7)),
                              ),
                            ),
                            _calendarShortcutChip(
                              label: 'In 30 days',
                              selected: DateUtils.isSameDay(
                                pickedDay,
                                today.add(const Duration(days: 30)),
                              ),
                              dark: true,
                              onTap: () => selectDate(
                                today.add(const Duration(days: 30)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F2631),
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  _calendarNavButton(
                                    icon: Icons.chevron_left_rounded,
                                    dark: true,
                                    onTap: canGoPrevious
                                        ? () {
                                            setSheetState(() {
                                              focusedDay = DateTime(
                                                focusedDay.year,
                                                focusedDay.month - 1,
                                              );
                                            });
                                          }
                                        : () {},
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: Text(
                                        _calendarMonthLabel(focusedDay),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.spaceGrotesk(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  _calendarNavButton(
                                    icon: Icons.chevron_right_rounded,
                                    dark: true,
                                    onTap: () {
                                      setSheetState(() {
                                        focusedDay = DateTime(
                                          focusedDay.year,
                                          focusedDay.month + 1,
                                        );
                                      });
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TableCalendar<_CalendarEventData>(
                                firstDay: DateTime(today.year - 1, 1, 1),
                                lastDay: lastDay,
                                focusedDay: focusedDay,
                                currentDay: today,
                                headerVisible: false,
                                availableCalendarFormats: const {
                                  CalendarFormat.month: 'Month',
                                },
                                calendarFormat: CalendarFormat.month,
                                availableGestures:
                                    AvailableGestures.horizontalSwipe,
                                startingDayOfWeek: StartingDayOfWeek.monday,
                                rowHeight: 38,
                                daysOfWeekHeight: 22,
                                selectedDayPredicate: (day) =>
                                    isSameDay(day, pickedDay),
                                enabledDayPredicate: (day) =>
                                    !day.isBefore(today),
                                eventLoader: _eventsForDate,
                                onDaySelected: (selectedDay, _) =>
                                    selectDate(selectedDay),
                                onPageChanged: (pageDay) {
                                  setSheetState(() {
                                    focusedDay = DateTime(
                                      pageDay.year,
                                      pageDay.month,
                                    );
                                  });
                                },
                                calendarStyle: const CalendarStyle(
                                  outsideDaysVisible: true,
                                  isTodayHighlighted: false,
                                  markersMaxCount: 1,
                                  cellMargin: EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 4,
                                  ),
                                  cellPadding: EdgeInsets.zero,
                                  defaultDecoration: BoxDecoration(
                                    color: Colors.transparent,
                                  ),
                                  outsideDecoration: BoxDecoration(
                                    color: Colors.transparent,
                                  ),
                                  todayDecoration: BoxDecoration(
                                    color: Colors.transparent,
                                  ),
                                  selectedDecoration: BoxDecoration(
                                    color: Colors.transparent,
                                  ),
                                  disabledDecoration: BoxDecoration(
                                    color: Colors.transparent,
                                  ),
                                ),
                                daysOfWeekStyle: DaysOfWeekStyle(
                                  weekdayStyle: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.38),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  weekendStyle: GoogleFonts.inter(
                                    color: Colors.white.withValues(alpha: 0.38),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                calendarBuilders:
                                    CalendarBuilders<_CalendarEventData>(
                                      dowBuilder: (context, day) {
                                        const labels = [
                                          'M',
                                          'T',
                                          'W',
                                          'T',
                                          'F',
                                          'S',
                                          'S',
                                        ];
                                        return Center(
                                          child: Text(
                                            labels[day.weekday - 1],
                                            style: GoogleFonts.inter(
                                              color: Colors.white.withValues(
                                                alpha: 0.36,
                                              ),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        );
                                      },
                                      defaultBuilder: (context, day, _) =>
                                          _calendarTableDay(
                                            day: day,
                                            mobile: false,
                                            selected: false,
                                            today: false,
                                            outside: false,
                                            disabled: false,
                                            eventCount: _eventCountForDate(day),
                                          ),
                                      todayBuilder: (context, day, _) =>
                                          _calendarTableDay(
                                            day: day,
                                            mobile: false,
                                            selected: false,
                                            today: true,
                                            outside: false,
                                            disabled: false,
                                            eventCount: _eventCountForDate(day),
                                          ),
                                      selectedBuilder: (context, day, _) =>
                                          _calendarTableDay(
                                            day: day,
                                            mobile: false,
                                            selected: true,
                                            today: DateUtils.isSameDay(
                                              day,
                                              today,
                                            ),
                                            outside: false,
                                            disabled: false,
                                            eventCount: _eventCountForDate(day),
                                          ),
                                      outsideBuilder: (context, day, _) =>
                                          _calendarTableDay(
                                            day: day,
                                            mobile: false,
                                            selected: false,
                                            today: false,
                                            outside: true,
                                            disabled: true,
                                            eventCount: 0,
                                          ),
                                      disabledBuilder: (context, day, _) =>
                                          _calendarTableDay(
                                            day: day,
                                            mobile: false,
                                            selected: false,
                                            today: false,
                                            outside: false,
                                            disabled: true,
                                            eventCount: _eventCountForDate(day),
                                          ),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(18),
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
                                  Icons.event_available_rounded,
                                  color: veryDarkPurple,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _calendarShortDateLabel(pickedDay),
                                      style: GoogleFonts.spaceGrotesk(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      previewEvent == null
                                          ? 'No events yet for this date.'
                                          : '${previewEvent.title} at ${previewEvent.time} - ${previewEvent.place}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        color: Colors.white.withValues(
                                          alpha: 0.68,
                                        ),
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.of(sheetContext).pop(),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: Text(
                                  'Cancel',
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                onPressed: () {
                                  Navigator.of(sheetContext).pop();
                                  _jumpToCalendarDate(pickedDay);
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFF6C447),
                                  foregroundColor: veryDarkPurple,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: Text(
                                  'Use Date',
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w800,
                                  ),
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
            );
          },
        );
      },
    );
  }

  void _setHoveredCalendarDate(DateTime? date) {
    final normalized = date == null ? null : DateUtils.dateOnly(date);
    if (DateUtils.isSameDay(_hoveredCalendarDate, normalized)) {
      return;
    }

    setState(() {
      _hoveredCalendarDate = normalized;
    });
  }

  Widget _buildCalendarHoverDay({
    required DateTime day,
    required bool mobile,
    required bool selected,
    required bool today,
    required bool outside,
    required bool disabled,
    required int eventCount,
  }) {
    final isHovered = DateUtils.isSameDay(_hoveredCalendarDate, day);
    final content = AnimatedScale(
      scale: isHovered ? 1.05 : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: _calendarTableDay(
        day: day,
        mobile: mobile,
        selected: selected,
        today: today,
        outside: outside,
        disabled: disabled,
        eventCount: eventCount,
      ),
    );

    if (mobile || disabled) {
      return content;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _setHoveredCalendarDate(day),
      onExit: (_) => _setHoveredCalendarDate(null),
      child: content,
    );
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
      useRootNavigator: true,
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
    _stopProductsLiveRefresh();
    unawaited(_bluetoothBridge.stopPolling());
    _campaignMapController.dispose();
    _productNameController.dispose();
    _barcodeController.dispose();
    _skuController.dispose();
    _categoryController.dispose();
    _brandController.dispose();
    _unitController.dispose();
    _descriptionController.dispose();
    _productSearchController.dispose();
    _productsHorizontalScrollController.dispose();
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
          drawer: mobile
              ? Drawer(
                  width: 324,
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: _sidebar(mini: false),
                    ),
                  ),
                )
              : null,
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
                          opacity: 0.3,
                          child: Image.asset(
                            'assets/textures/texture.jpg',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const Positioned.fill(
                        child: AppTextureOverlay(
                          opacity: 0.28,
                          minIconAlpha: 0.32,
                          maxIconAlpha: 0.56,
                        ),
                      ),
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
    final showSearch = section != HomeSection.register;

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
          if (showSearch)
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
            )
          else
            const Spacer(),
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
                    label: 'Register',
                    selected: section == HomeSection.register,
                    onTap: () => select(HomeSection.register),
                  ),
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Products',
                    selected: section == HomeSection.products,
                    onTap: () => select(HomeSection.products),
                  ),
                  const SizedBox(height: 8),
                  _subNavTile(
                    label: 'Receive',
                    selected: section == HomeSection.receive,
                    onTap: () => select(HomeSection.receive),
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
                    Icons.add_box_rounded,
                    section == HomeSection.register,
                    () => select(HomeSection.register),
                  ),
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.inventory_rounded,
                    section == HomeSection.products,
                    () => select(HomeSection.products),
                  ),
                  const SizedBox(height: 8),
                  _miniChildTile(
                    Icons.move_to_inbox_rounded,
                    section == HomeSection.receive,
                    () => select(HomeSection.receive),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: veryDarkPurple.withValues(alpha: 0.62),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _branchSelectorCard(bool mini) {
    final branchItems = _branchMenuItems;
    final current = branchItems.firstWhere(
      (branch) => branch.name == currentBranch,
      orElse: () => branchItems.first,
    );

    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      tooltip: 'Switch branch',
      color: Colors.white,
      elevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      onSelected: (value) {
        final branch = _findProductBranchByReferenceOrName(value);
        if (branch != null) {
          unawaited(_handleProductBranchSelection(branch));
        } else {
          setState(() => currentBranch = value);
        }
      },
      itemBuilder: (context) => branchItems
          .map(
            (branch) => PopupMenuItem<String>(
              value: branch.reference ?? branch.name,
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
    final mapControlButtons = <Widget>[
      _mapControlButton(
        icon: Icons.add_rounded,
        label: 'Zoom in',
        onPressed: () => _zoomCampaignMap(0.7),
      ),
      _mapControlButton(
        icon: Icons.remove_rounded,
        label: 'Zoom out',
        onPressed: () => _zoomCampaignMap(-0.7),
      ),
      _mapControlButton(
        icon: Icons.restart_alt_rounded,
        label: 'Reset map',
        onPressed: _resetCampaignMap,
      ),
      _mapToggleLabelsButton(compact: compact),
    ];

    return Container(
      height: compact ? 520 : 450,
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: MouseRegion(
                cursor: _isDraggingCampaignMap
                    ? SystemMouseCursors.grabbing
                    : SystemMouseCursors.grab,
                child: Listener(
                  onPointerDown: (_) {
                    if (_isDraggingCampaignMap) return;
                    setState(() {
                      _isDraggingCampaignMap = true;
                    });
                  },
                  onPointerUp: (_) {
                    if (!_isDraggingCampaignMap) return;
                    setState(() {
                      _isDraggingCampaignMap = false;
                    });
                  },
                  onPointerCancel: (_) {
                    if (!_isDraggingCampaignMap) return;
                    setState(() {
                      _isDraggingCampaignMap = false;
                    });
                  },
                  child: FlutterMap(
                    mapController: _campaignMapController,
                    options: const MapOptions(
                      initialCenter: _campaignMapCenter,
                      initialZoom: _campaignMapZoom,
                      minZoom: 4,
                      maxZoom: 18,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.varoti.mutengesi',
                      ),
                      MarkerLayer(
                        markers: branchMapPoints
                            .map((point) {
                              final showLabel =
                                  _showAllMapLabels ||
                                  _hoveredMapPointName == point.name;
                              return Marker(
                                point: point.position,
                                width: showLabel ? (compact ? 120 : 140) : 56,
                                height: showLabel ? 92 : 56,
                                child: MouseRegion(
                                  onEnter: (_) {
                                    if (_hoveredMapPointName == point.name) {
                                      return;
                                    }
                                    setState(() {
                                      _hoveredMapPointName = point.name;
                                    });
                                  },
                                  onExit: (_) {
                                    if (_hoveredMapPointName != point.name) {
                                      return;
                                    }
                                    setState(() {
                                      _hoveredMapPointName = null;
                                    });
                                  },
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _hoveredMapPointName =
                                            _hoveredMapPointName == point.name
                                            ? null
                                            : point.name;
                                      });
                                    },
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: OverflowBox(
                                        alignment: Alignment.bottomCenter,
                                        minWidth: 56,
                                        maxWidth: compact ? 120 : 140,
                                        minHeight: 56,
                                        maxHeight: 92,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 220,
                                              ),
                                              switchInCurve:
                                                  Curves.easeOutQuart,
                                              switchOutCurve:
                                                  Curves.easeInQuart,
                                              transitionBuilder:
                                                  (child, animation) {
                                                    final slide = Tween<Offset>(
                                                      begin: const Offset(
                                                        0,
                                                        0.14,
                                                      ),
                                                      end: Offset.zero,
                                                    ).animate(animation);
                                                    return FadeTransition(
                                                      opacity: CurvedAnimation(
                                                        parent: animation,
                                                        curve: Curves.easeOut,
                                                      ),
                                                      child: SlideTransition(
                                                        position: slide,
                                                        child: child,
                                                      ),
                                                    );
                                                  },
                                              layoutBuilder:
                                                  (
                                                    currentChild,
                                                    previousChildren,
                                                  ) {
                                                    return Stack(
                                                      alignment: Alignment
                                                          .bottomCenter,
                                                      clipBehavior: Clip.none,
                                                      children: <Widget>[
                                                        ...previousChildren,
                                                        if (currentChild !=
                                                            null)
                                                          currentChild,
                                                      ],
                                                    );
                                                  },
                                              child: showLabel
                                                  ? Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            bottom: 8,
                                                          ),
                                                      child: _mapMarkerLabel(
                                                        point: point,
                                                        compact: compact,
                                                      ),
                                                    )
                                                  : const SizedBox(
                                                      key: ValueKey<String>(
                                                        'map-label-hidden',
                                                      ),
                                                      height: 0,
                                                    ),
                                            ),
                                            _AnimatedMapDot(
                                              color: point.color,
                                              active: showLabel,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            })
                            .toList(growable: false),
                      ),
                      RichAttributionWidget(
                        attributions: const [
                          TextSourceAttribution('OpenStreetMap contributors'),
                        ],
                        showFlutterMapAttribution: false,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x16000000),
                      blurRadius: 12,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Text(
                  'Branches',
                  style: GoogleFonts.spaceGrotesk(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    fontSize: compact ? 13 : 15,
                  ),
                ),
              ),
            ),
            Positioned(
              top: compact ? 64 : 16,
              left: compact ? 16 : null,
              right: compact ? null : 16,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: deepPurple.withValues(alpha: 0.08)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x16000000),
                      blurRadius: 16,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: compact
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children:
                            mapControlButtons
                                .expand(
                                  (button) => [
                                    button,
                                    const SizedBox(width: 6),
                                  ],
                                )
                                .toList()
                              ..removeLast(),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: mapControlButtons,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapMarkerLabel({
    required _MapBranchPoint point,
    required bool compact,
  }) {
    return Text(
      key: ValueKey<String>(point.name),
      point.city,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: GoogleFonts.spaceGrotesk(
        color: const Color(0xFFF6C447),
        fontSize: compact ? 13 : 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.15,
        shadows: [
          Shadow(
            color: const Color(0xFF0D1726).withValues(alpha: 0.55),
            blurRadius: 16,
            offset: const Offset(0, 3),
          ),
          Shadow(color: Colors.white.withValues(alpha: 0.68), blurRadius: 10),
          Shadow(color: point.color.withValues(alpha: 0.3), blurRadius: 16),
        ],
      ),
    );
  }

  Widget _mapToggleLabelsButton({required bool compact}) {
    final isActive = _showAllMapLabels;

    if (compact) {
      return _mapControlButton(
        icon: isActive
            ? Icons.visibility_off_rounded
            : Icons.visibility_rounded,
        label: isActive ? 'Hide branch names' : 'Show all branch names',
        onPressed: () {
          setState(() {
            _showAllMapLabels = !_showAllMapLabels;
            if (_showAllMapLabels) {
              _hoveredMapPointName = null;
            }
          });
        },
        active: isActive,
      );
    }

    return FilledButton.icon(
      onPressed: () {
        setState(() {
          _showAllMapLabels = !_showAllMapLabels;
          if (_showAllMapLabels) {
            _hoveredMapPointName = null;
          }
        });
      },
      style: FilledButton.styleFrom(
        backgroundColor: isActive
            ? deepPurple
            : Colors.white.withValues(alpha: 0.94),
        foregroundColor: isActive ? Colors.white : deepPurple,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: Icon(
        isActive ? Icons.visibility_off_rounded : Icons.visibility_rounded,
        size: 18,
      ),
      label: Text(
        isActive ? 'Hide names' : 'Show all names',
        style: GoogleFonts.inter(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _mapControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool active = false,
  }) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: active ? deepPurple : const Color(0xFFF9F6F1),
        foregroundColor: active ? Colors.white : deepPurple,
        minimumSize: const Size(42, 42),
        padding: EdgeInsets.zero,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Tooltip(message: label, child: Icon(icon, size: 18)),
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
      case HomeSection.products:
        return _productsSection(mobile);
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
                    const SizedBox(height: 14),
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
        ? white90
        : isBalance
        ? veryDarkPurple.withValues(alpha: 0.58)
        : veryDarkPurple.withValues(alpha: 0.46);

    return Container(
      padding: EdgeInsets.all(phone ? 14 : 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: isHighlighted
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF20142F), deepPurple, vibrantOrange],
              )
            : null,
        color: isHighlighted
            ? null
            : isBalance
            ? Colors.white
            : Colors.white,
        border: Border.all(
          color: isHighlighted
              ? Colors.white.withValues(alpha: 0.08)
              : isBalance
              ? deepPurple.withValues(alpha: 0.1)
              : deepPurple.withValues(alpha: 0.04),
        ),
        image: hasTexture
            ? DecorationImage(
                image: AssetImage('assets/textures/texture.jpg'),
                fit: BoxFit.cover,
                opacity: isHighlighted
                    ? (phone ? 0.1 : 0.14)
                    : (phone ? 0.08 : 0.12),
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
                      ? Colors.white.withValues(alpha: 0.2)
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
                      color: Colors.white.withValues(alpha: 0.18),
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
                        : isBalance
                        ? deepPurple.withValues(alpha: 0.06)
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
                      : isBalance
                      ? deepPurple.withValues(alpha: 0.08)
                      : metric.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  metric.change,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: isHighlighted
                        ? white90
                        : isBalance
                        ? deepPurple
                        : metric.accent,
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
    final selectedEvents = _eventsForDate(_selectedCalendarDate);
    final previewDate = _hoveredCalendarDate ?? _selectedCalendarDate;
    final previewEvents = _eventsForDate(previewDate);
    final previewEvent = previewEvents.isEmpty ? null : previewEvents.first;
    final today = DateUtils.dateOnly(DateTime.now());
    final calendarFirstDay = DateTime(today.year - 1, 1, 1);
    final quickFutureDates = <MapEntry<String, DateTime>>[
      MapEntry('Tomorrow', today.add(const Duration(days: 1))),
      MapEntry('Next 7 days', today.add(const Duration(days: 7))),
      MapEntry('In 30 days', today.add(const Duration(days: 30))),
    ];
    final previewTitle = _hoveredCalendarDate == null
        ? 'How to schedule'
        : _calendarShortDateLabel(previewDate);
    final previewMessage = _hoveredCalendarDate == null
        ? 'Pick a future date above, then tap Schedule to save an event for that day.'
        : previewEvent == null
        ? 'No events planned for this date yet.'
        : '${previewEvent.title} at ${previewEvent.time} in ${previewEvent.place}.';

    return _panel(
      title: 'Events',
      subtitle: 'Plan branch meetings, supplier visits, and stock checks',
      trailing: Material(
        color: const Color(0xFF1F2631),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: _openEventComposer,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  'Schedule',
                  style: GoogleFonts.spaceGrotesk(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              mobile ? 16 : 20,
              mobile ? 16 : 20,
              mobile ? 16 : 20,
              mobile ? 18 : 20,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF1F2631),
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 22,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _calendarNavButton(
                      icon: Icons.chevron_left_rounded,
                      dark: true,
                      onTap: () {
                        setState(() {
                          _calendarMonth = DateTime(
                            _calendarMonth.year,
                            _calendarMonth.month - 1,
                          );
                        });
                      },
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          _calendarMonthLabel(_calendarMonth),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.spaceGrotesk(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: mobile ? 16 : 18,
                          ),
                        ),
                      ),
                    ),
                    _calendarNavButton(
                      icon: Icons.chevron_right_rounded,
                      dark: true,
                      onTap: () {
                        setState(() {
                          _calendarMonth = DateTime(
                            _calendarMonth.year,
                            _calendarMonth.month + 1,
                          );
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TableCalendar<_CalendarEventData>(
                  firstDay: calendarFirstDay,
                  lastDay: DateTime(today.year + 5, 12, 31),
                  focusedDay: _calendarMonth,
                  currentDay: today,
                  headerVisible: false,
                  availableCalendarFormats: const {
                    CalendarFormat.month: 'Month',
                  },
                  calendarFormat: CalendarFormat.month,
                  availableGestures: AvailableGestures.horizontalSwipe,
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  rowHeight: mobile ? 36 : 40,
                  daysOfWeekHeight: 22,
                  selectedDayPredicate: (day) =>
                      isSameDay(day, _selectedCalendarDate),
                  enabledDayPredicate: (day) => !day.isBefore(today),
                  eventLoader: _eventsForDate,
                  onDaySelected: (selectedDay, focusedDay) {
                    _jumpToCalendarDate(selectedDay);
                  },
                  onPageChanged: (focusedDay) {
                    setState(() {
                      _calendarMonth = DateTime(
                        focusedDay.year,
                        focusedDay.month,
                      );
                      _hoveredCalendarDate = null;
                    });
                  },
                  calendarStyle: const CalendarStyle(
                    outsideDaysVisible: true,
                    isTodayHighlighted: false,
                    markersMaxCount: 1,
                    cellMargin: EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    cellPadding: EdgeInsets.zero,
                    defaultDecoration: BoxDecoration(color: Colors.transparent),
                    outsideDecoration: BoxDecoration(color: Colors.transparent),
                    todayDecoration: BoxDecoration(color: Colors.transparent),
                    selectedDecoration: BoxDecoration(
                      color: Colors.transparent,
                    ),
                    disabledDecoration: BoxDecoration(
                      color: Colors.transparent,
                    ),
                  ),
                  daysOfWeekStyle: DaysOfWeekStyle(
                    weekdayStyle: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.38),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                    weekendStyle: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.38),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  calendarBuilders: CalendarBuilders<_CalendarEventData>(
                    dowBuilder: (context, day) {
                      const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                      final label = labels[day.weekday - 1];
                      return Center(
                        child: Text(
                          label,
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.36),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    },
                    defaultBuilder: (context, day, focusedDay) =>
                        _buildCalendarHoverDay(
                          day: day,
                          mobile: mobile,
                          selected: false,
                          today: false,
                          outside: false,
                          disabled: false,
                          eventCount: _eventCountForDate(day),
                        ),
                    todayBuilder: (context, day, focusedDay) =>
                        _buildCalendarHoverDay(
                          day: day,
                          mobile: mobile,
                          selected: false,
                          today: true,
                          outside: false,
                          disabled: false,
                          eventCount: _eventCountForDate(day),
                        ),
                    selectedBuilder: (context, day, focusedDay) =>
                        _buildCalendarHoverDay(
                          day: day,
                          mobile: mobile,
                          selected: true,
                          today: DateUtils.isSameDay(day, today),
                          outside: false,
                          disabled: false,
                          eventCount: _eventCountForDate(day),
                        ),
                    outsideBuilder: (context, day, focusedDay) =>
                        _buildCalendarHoverDay(
                          day: day,
                          mobile: mobile,
                          selected: false,
                          today: false,
                          outside: true,
                          disabled: true,
                          eventCount: 0,
                        ),
                    disabledBuilder: (context, day, focusedDay) =>
                        _buildCalendarHoverDay(
                          day: day,
                          mobile: mobile,
                          selected: false,
                          today: false,
                          outside: false,
                          disabled: true,
                          eventCount: _eventCountForDate(day),
                        ),
                  ),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...quickFutureDates.map(
                        (item) => _calendarShortcutChip(
                          label: item.key,
                          selected: DateUtils.isSameDay(
                            _selectedCalendarDate,
                            item.value,
                          ),
                          dark: true,
                          onTap: () => _jumpToCalendarDate(item.value),
                        ),
                      ),
                      _calendarShortcutChip(
                        label: mobile ? 'Future' : 'Pick future date',
                        selected: false,
                        icon: Icons.calendar_month_rounded,
                        dark: true,
                        onTap: _pickFutureCalendarDate,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.touch_app_rounded,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        mobile
                            ? 'Pick a future date, then tap Schedule to add a new event.'
                            : 'Hover any future date to preview events, then tap Schedule to add a new one.',
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.66),
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(mobile ? 18 : 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: deepPurple.withValues(alpha: 0.06)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 18,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: mobile ? double.infinity : 340,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Agenda',
                            style: GoogleFonts.spaceGrotesk(
                              color: veryDarkPurple,
                              fontWeight: FontWeight.w700,
                              fontSize: mobile ? 20 : 22,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _calendarLongDateLabel(_selectedCalendarDate),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: veryDarkPurple.withValues(alpha: 0.48),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: deepPurple.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        selectedEvents.length == 1
                            ? '1 event'
                            : '${selectedEvents.length} events',
                        style: GoogleFonts.inter(
                          color: deepPurple,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F3ED),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: deepPurple.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _hoveredCalendarDate == null
                              ? Icons.info_outline_rounded
                              : Icons.event_available_rounded,
                          color: deepPurple,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              previewTitle,
                              style: GoogleFonts.spaceGrotesk(
                                color: veryDarkPurple,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              previewMessage,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: veryDarkPurple.withValues(alpha: 0.68),
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (selectedEvents.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F3ED),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: deepPurple.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.event_busy_rounded,
                            color: deepPurple,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No events scheduled yet',
                                style: GoogleFonts.spaceGrotesk(
                                  color: veryDarkPurple,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Choose a future date above, then tap Schedule to add a branch meeting, stock audit, or supplier visit.',
                                style: GoogleFonts.inter(
                                  color: veryDarkPurple.withValues(alpha: 0.48),
                                  fontSize: 12,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  SizedBox(
                    height: mobile ? 196 : 222,
                    child: ScrollConfiguration(
                      behavior: const MaterialScrollBehavior().copyWith(
                        scrollbars: false,
                      ),
                      child: ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: selectedEvents.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final event = selectedEvents[index];
                          return _modernCalendarEventRow(
                            event: event,
                            mobile: mobile,
                            isLast: index == selectedEvents.length - 1,
                          );
                        },
                      ),
                    ),
                  ),
              ],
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
      useRootNavigator: true,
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
                      Center(
                        child: Container(
                          width: 46,
                          height: 5,
                          decoration: BoxDecoration(
                            color: veryDarkPurple.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Schedule event',
                        style: GoogleFonts.spaceGrotesk(
                          color: veryDarkPurple,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add a branch meeting, POS audit, or supplier visit for ${_calendarLongDateLabel(_selectedCalendarDate)}.',
                        style: GoogleFonts.inter(
                          color: veryDarkPurple.withValues(alpha: 0.45),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F4ED),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: deepPurple.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.calendar_today_rounded,
                                color: deepPurple,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _calendarLongDateLabel(_selectedCalendarDate),
                                style: GoogleFonts.spaceGrotesk(
                                  color: veryDarkPurple,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: titleController,
                        style: GoogleFonts.inter(color: veryDarkPurple),
                        decoration: _eventComposerFieldDecoration(
                          label: 'Event title',
                          icon: Icons.event_note_rounded,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: placeController,
                        style: GoogleFonts.inter(color: veryDarkPurple),
                        decoration: _eventComposerFieldDecoration(
                          label: 'Branch or location',
                          icon: Icons.place_rounded,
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
                        style: GoogleFonts.inter(color: veryDarkPurple),
                        onChanged: (value) {
                          if (value == null) return;
                          setSheetState(() => selectedTime = value);
                        },
                        decoration: _eventComposerFieldDecoration(
                          label: 'Time',
                          icon: Icons.schedule_rounded,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: deepPurple.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: deepPurple,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Keep it short and clear so teams can scan the agenda quickly.',
                                style: GoogleFonts.inter(
                                  color: veryDarkPurple.withValues(alpha: 0.6),
                                  fontSize: 11,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: veryDarkPurple,
                                side: BorderSide(
                                  color: deepPurple.withValues(alpha: 0.12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: GoogleFonts.spaceGrotesk(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                final title = titleController.text.trim();
                                final place = placeController.text.trim();
                                if (title.isEmpty || place.isEmpty) return;

                                setState(() {
                                  calendarEvents.add(
                                    _CalendarEventData(
                                      date: _selectedCalendarDate,
                                      time: selectedTime,
                                      title: title,
                                      place: place,
                                      color: _eventColorForTime(selectedTime),
                                    ),
                                  );
                                  _calendarMonth = DateTime(
                                    _selectedCalendarDate.year,
                                    _selectedCalendarDate.month,
                                  );
                                });
                                Navigator.of(sheetContext).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1E2636),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                elevation: 0,
                              ),
                              child: Text(
                                'Save event',
                                style: GoogleFonts.spaceGrotesk(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ),
                        ],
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

  InputDecoration _eventComposerFieldDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.inter(
        color: veryDarkPurple.withValues(alpha: 0.55),
      ),
      prefixIcon: Icon(icon, color: deepPurple),
      filled: true,
      fillColor: const Color(0xFFF8F4ED),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: deepPurple.withValues(alpha: 0.18)),
      ),
    );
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

  Widget _calendarNavButton({
    required IconData icon,
    required VoidCallback onTap,
    bool dark = false,
  }) {
    return Material(
      color: dark ? const Color(0xFF2A313D) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            icon,
            color: dark ? Colors.white : veryDarkPurple,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _calendarShortcutChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
    bool dark = false,
  }) {
    final backgroundColor = dark
        ? (selected ? const Color(0xFFF6C447) : const Color(0xFF2A313D))
        : (selected ? deepPurple : Colors.white.withValues(alpha: 0.92));
    final foregroundColor = dark
        ? (selected ? veryDarkPurple : Colors.white.withValues(alpha: 0.92))
        : (selected ? Colors.white : veryDarkPurple);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? Colors.transparent
                  : dark
                  ? Colors.white.withValues(alpha: 0.06)
                  : deepPurple.withValues(alpha: 0.08),
            ),
            boxShadow: dark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x11000000),
                      blurRadius: 12,
                      offset: Offset(0, 6),
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: foregroundColor),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: GoogleFonts.inter(
                  color: foregroundColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _calendarTableDay({
    required DateTime day,
    required bool mobile,
    required bool selected,
    required bool today,
    required bool outside,
    required bool disabled,
    required int eventCount,
  }) {
    final textColor = selected
        ? veryDarkPurple
        : disabled
        ? Colors.white.withValues(alpha: 0.16)
        : outside
        ? Colors.white.withValues(alpha: 0.24)
        : Colors.white.withValues(alpha: 0.92);

    return Center(
      child: Container(
        width: mobile ? 26 : 28,
        height: mobile ? 28 : 30,
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFF6C447)
              : today
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: today && !selected
              ? Border.all(color: Colors.white.withValues(alpha: 0.22))
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              '${day.day}',
              style: GoogleFonts.inter(
                color: textColor,
                fontSize: mobile ? 11 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!selected && eventCount > 0 && !disabled)
              Positioned(
                bottom: 4,
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF6C447),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _calendarEventRow({
    required _CalendarEventData event,
    required bool mobile,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: event.color.withValues(alpha: 0.16)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: mobile ? 48 : 54,
            height: mobile ? 48 : 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [event.color, event.color.withValues(alpha: 0.72)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(height: 2),
                Text(
                  event.time.split(' ').first,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: GoogleFonts.poppins(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                    fontSize: mobile ? 14 : 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${event.time}  •  ${event.place}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.48),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (!mobile) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: event.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Scheduled',
                style: GoogleFonts.inter(
                  color: event.color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modernCalendarEventRow({
    required _CalendarEventData event,
    required bool mobile,
    required bool isLast,
  }) {
    final timeParts = event.time.split(' ');
    final timeValue = timeParts.isNotEmpty ? timeParts.first : event.time;
    final timeSuffix = timeParts.length > 1 ? timeParts.last : '';
    final secondaryColor =
        Color.lerp(event.color, Colors.black, 0.18) ??
        event.color.withValues(alpha: 0.88);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: mobile ? 56 : 64,
          child: Column(
            children: [
              const SizedBox(height: 6),
              Text(
                timeValue,
                style: GoogleFonts.spaceGrotesk(
                  color: event.color,
                  fontSize: mobile ? 12 : 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (timeSuffix.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  timeSuffix,
                  style: GoogleFonts.inter(
                    color: event.color.withValues(alpha: 0.65),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
              if (!isLast) ...[
                const SizedBox(height: 10),
                Container(
                  width: 2,
                  height: mobile ? 48 : 54,
                  decoration: BoxDecoration(
                    color: event.color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: mobile ? 14 : 16,
              vertical: mobile ? 12 : 14,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [event.color, secondaryColor],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: event.color.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.spaceGrotesk(
                    color: Colors.white,
                    fontSize: mobile ? 14 : 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.place_rounded,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.82),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        event.place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _calendarShortDateLabel(event.date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.76),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
                  style: GoogleFonts.spaceGrotesk(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.business} - ${item.region}',
                  style: GoogleFonts.manrope(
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

  Widget _productsSection(bool mobile) {
    _ensureProductsLiveRefresh();

    final filteredProductCount = _filteredSortedProducts.length;
    final hasSearch = _productSearchController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _productsHeaderCard(mobile),
        const SizedBox(height: 18),
        _panel(
          title: 'Product List',
          subtitle: 'Branch catalog and product images',
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: vibrantOrange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              hasSearch
                  ? '$filteredProductCount of ${_products.length}'
                  : '${_products.length} items',
              style: GoogleFonts.inter(
                color: vibrantOrange,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          child: Column(
            children: [
              _productsToolbar(),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final desktopTable = _isDesktopLikePlatform;
                  final useCards = !desktopTable;
                  final tabletCards =
                      useCards &&
                      constraints.maxWidth >= 700 &&
                      constraints.maxWidth < 1080;
                  return _productsResults(
                    useCards: useCards,
                    tablet: tabletCards,
                    cardColumns: tabletCards ? 2 : 1,
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _productsResults({
    required bool useCards,
    required bool tablet,
    required int cardColumns,
  }) {
    if (_productsError != null) {
      return _productListNotice(_productsError!);
    }

    if (_isLoadingProducts && _products.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 34),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_products.isEmpty) {
      return _productListNotice('No products found for this branch.');
    }

    final filteredProducts = _filteredSortedProducts;
    if (filteredProducts.isEmpty) {
      return _productListNotice('No products match this search.');
    }

    final pageSize = _productsPageSize(
      useCards: useCards,
      tablet: tablet,
      cardColumns: cardColumns,
    );
    final totalPages = _productsTotalPages(pageSize, filteredProducts);
    final safePage = _productsPage.clamp(0, totalPages - 1).toInt();
    final pageItems = _productsPageItems(pageSize, safePage, filteredProducts);

    if (safePage != _productsPage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _productsPage = safePage);
      });
    }

    return Column(
      children: [
        useCards
            ? _productsCardList(pageItems, columns: cardColumns)
            : _productsTable(pageItems),
        const SizedBox(height: 16),
        _productsPagination(
          pageSize: pageSize,
          page: safePage,
          totalPages: totalPages,
          totalItems: filteredProducts.length,
        ),
      ],
    );
  }

  int _productsPageSize({
    required bool useCards,
    required bool tablet,
    required int cardColumns,
  }) {
    if (_productsPageSizeOverride != null) return _productsPageSizeOverride!;
    if (useCards) return cardColumns > 1 ? 6 : 4;
    if (tablet) return 6;
    return 8;
  }

  int _productsTotalPages(int pageSize, [List<ProductCatalogProduct>? source]) {
    final products = source ?? _filteredSortedProducts;
    if (products.isEmpty) return 1;
    return ((products.length - 1) ~/ pageSize) + 1;
  }

  List<ProductCatalogProduct> _productsPageItems(
    int pageSize,
    int page, [
    List<ProductCatalogProduct>? source,
  ]) {
    final products = source ?? _filteredSortedProducts;
    final start = page * pageSize;
    final end = (start + pageSize).clamp(0, products.length);
    if (start >= products.length) return const <ProductCatalogProduct>[];
    return products.sublist(start, end);
  }

  List<ProductCatalogProduct> get _filteredSortedProducts {
    final query = _productSearchController.text.trim().toLowerCase();
    final products = query.isEmpty
        ? List<ProductCatalogProduct>.from(_products)
        : _products
              .where((product) => _productSearchText(product).contains(query))
              .toList();

    products.sort((a, b) {
      final comparison = _productSortValue(
        a,
        _productsSortKey,
      ).compareTo(_productSortValue(b, _productsSortKey));
      return _productsSortAscending ? comparison : -comparison;
    });
    return products;
  }

  String _productSearchText(ProductCatalogProduct product) {
    return [
      product.name,
      product.sku,
      product.barcode,
      product.categoryName,
      product.brandName,
      product.unitName,
      product.description,
      product.branchReference,
    ].whereType<String>().join(' ').toLowerCase();
  }

  String _productSortValue(ProductCatalogProduct product, String key) {
    return switch (key) {
      'sku' => product.sku?.trim().toLowerCase() ?? '',
      'barcode' => product.barcode?.trim().toLowerCase() ?? '',
      'category' => product.categoryName?.trim().toLowerCase() ?? '',
      'brand' => product.brandName?.trim().toLowerCase() ?? '',
      'unit' => product.unitName?.trim().toLowerCase() ?? '',
      'status' => product.isActive ? 'active' : 'inactive',
      _ => product.name.trim().toLowerCase(),
    };
  }

  Widget _productsHeaderCard(bool mobile) {
    final branchLabel = _selectedProductBranch?.displayLabel ?? 'No branch';

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(mobile ? 20 : 28),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [veryDarkPurple, deepPurple, vibrantOrange],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _FabricTexturePainter(onDark: true)),
            ),
            Positioned(
              right: -36,
              top: -28,
              child: Transform.rotate(
                angle: -0.24,
                child: Container(
                  width: 220,
                  height: 104,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
            ),
            Positioned(
              left: -42,
              bottom: -34,
              child: Transform.rotate(
                angle: 0.2,
                child: Container(
                  width: 240,
                  height: 108,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(38),
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
            ),
            mobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _productsHeaderText(branchLabel, mobile),
                      const SizedBox(height: 18),
                      _productsHeaderRefreshButton(expanded: true),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _productsHeaderText(branchLabel, mobile)),
                      const SizedBox(width: 18),
                      _productsHeaderRefreshButton(),
                    ],
                  ),
          ],
        ),
      ),
    );
  }

  Widget _productsHeaderText(String branchLabel, bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'Branch Products',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Products',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: mobile ? 26 : 32,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Browse every item saved under $branchLabel, including product pictures, SKU, barcode, and catalog links.',
          style: GoogleFonts.inter(color: white80, height: 1.5),
        ),
      ],
    );
  }

  Widget _productsHeaderRefreshButton({bool expanded = false}) {
    final button = FilledButton.icon(
      onPressed: _isLoadingProducts
          ? null
          : () => unawaited(_loadProductsForActiveBranch()),
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.68),
        foregroundColor: deepPurple,
        disabledForegroundColor: deepPurple.withValues(alpha: 0.5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: _isLoadingProducts
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh_rounded, size: 18),
      label: Text(
        'Refresh',
        style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700),
      ),
    );

    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }

  Widget _productsToolbar() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        final sortWidth = compact ? 176.0 : 190.0;
        final pageSizeWidth = compact ? 132.0 : 150.0;

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _productsSearchField(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _productsSortMenu()),
                  const SizedBox(width: 8),
                  _productsSortDirectionButton(),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: pageSizeWidth,
                    child: _productsPageSizeMenu(),
                  ),
                ],
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _productsSearchField()),
            const SizedBox(width: 12),
            SizedBox(width: sortWidth, child: _productsSortMenu()),
            const SizedBox(width: 8),
            _productsSortDirectionButton(),
            const SizedBox(width: 10),
            SizedBox(width: pageSizeWidth, child: _productsPageSizeMenu()),
          ],
        );
      },
    );
  }

  Widget _productsSearchField() {
    return TextField(
      controller: _productSearchController,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() => _productsPage = 0),
      onSubmitted: (_) => setState(() => _productsPage = 0),
      decoration: InputDecoration(
        hintText: 'Filter products',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _productSearchController.text.trim().isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _productSearchController.clear();
                  setState(() => _productsPage = 0);
                },
              ),
        filled: true,
        fillColor: const Color(0xFFFFFCF7),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: deepPurple.withValues(alpha: 0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: deepPurple.withValues(alpha: 0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: deepPurple, width: 1.6),
        ),
      ),
    );
  }

  Widget _productsSortMenu() {
    return _productsDropdown<String>(
      value: _productsSortKey,
      items: const {
        'name': 'Name',
        'sku': 'SKU',
        'barcode': 'Barcode',
        'category': 'Category',
        'brand': 'Brand',
        'unit': 'Unit',
        'status': 'Status',
      },
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _productsSortKey = value;
          _productsPage = 0;
        });
      },
    );
  }

  Widget _productsPageSizeMenu() {
    return _productsDropdown<int>(
      value: _productsPageSizeOverride ?? 8,
      items: const {
        4: '4 / page',
        6: '6 / page',
        8: '8 / page',
        12: '12 / page',
        20: '20 / page',
      },
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _productsPageSizeOverride = value;
          _productsPage = 0;
        });
      },
    );
  }

  Widget _productsDropdown<T>({
    required T value,
    required Map<T, String> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      onChanged: onChanged,
      isExpanded: true,
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFFFFFCF7),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: deepPurple.withValues(alpha: 0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: deepPurple.withValues(alpha: 0.12)),
        ),
      ),
      items: items.entries
          .map(
            (entry) => DropdownMenuItem<T>(
              value: entry.key,
              child: Text(
                entry.value,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: veryDarkPurple,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _productsSortDirectionButton() {
    return Tooltip(
      message: _productsSortAscending ? 'Ascending' : 'Descending',
      child: FilledButton(
        onPressed: () {
          setState(() {
            _productsSortAscending = !_productsSortAscending;
            _productsPage = 0;
          });
        },
        style: FilledButton.styleFrom(
          backgroundColor: deepPurple,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Icon(
          _productsSortAscending
              ? Icons.arrow_upward_rounded
              : Icons.arrow_downward_rounded,
          size: 20,
        ),
      ),
    );
  }

  Widget _productListNotice(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F3EC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: deepPurple.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.inventory_2_rounded, color: deepPurple),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                color: veryDarkPurple.withValues(alpha: 0.65),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productsCardList(
    List<ProductCatalogProduct> products, {
    required int columns,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useGrid = columns > 1 && constraints.maxWidth >= 680;
        if (!useGrid) {
          return Column(
            children: List<Widget>.generate(products.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _productMobileCard(products[index], index: index),
              );
            }),
          );
        }

        const gap = 12.0;
        final cardWidth = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: List<Widget>.generate(products.length, (index) {
            return SizedBox(
              width: cardWidth,
              child: _productMobileCard(products[index], index: index),
            );
          }),
        );
      },
    );
  }

  Color _productCardAccent(int index) {
    const palette = <Color>[
      Color(0xFF0EA5E9),
      Color(0xFF22C55E),
      Color(0xFFF97316),
      Color(0xFF8B5CF6),
      Color(0xFF14B8A6),
      Color(0xFFE11D48),
    ];
    return palette[index % palette.length];
  }

  Widget _productMobileCard(
    ProductCatalogProduct product, {
    required int index,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 360;
        final imageSize = narrow ? 88.0 : 104.0;
        final accent = _productCardAccent(index);

        return Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(Colors.white, accent, 0.055)!, Colors.white],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.16)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C000000),
                blurRadius: 18,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 6,
                bottom: 6,
                child: Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _productThumbnail(product, size: imageSize),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _productCardDetails(product, accent: accent),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _productCardDetails(ProductCatalogProduct product, {Color? accent}) {
    final chipAccent = accent ?? deepPurple;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  color: veryDarkPurple,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _productStatusPill(product.isActive),
          ],
        ),
        if (product.description?.trim().isNotEmpty == true) ...[
          const SizedBox(height: 5),
          Text(
            product.description!.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.48),
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _productInfoChip('SKU', product.sku, accent: chipAccent),
            _productInfoChip('Barcode', product.barcode, accent: chipAccent),
            _productInfoChip(
              'Category',
              product.categoryName,
              accent: chipAccent,
            ),
            _productInfoChip('Brand', product.brandName, accent: chipAccent),
            _productInfoChip('Unit', product.unitName, accent: chipAccent),
          ],
        ),
      ],
    );
  }

  Widget _productInfoChip(String label, String? value, {Color? accent}) {
    final text = value?.trim();
    final chipAccent = accent ?? deepPurple;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: chipAccent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '$label: ${text == null || text.isEmpty ? '-' : text}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: veryDarkPurple.withValues(alpha: 0.72),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _productsPagination({
    required int pageSize,
    required int page,
    required int totalPages,
    required int totalItems,
  }) {
    final start = totalItems == 0 ? 0 : (page * pageSize) + 1;
    final end = ((page + 1) * pageSize).clamp(0, totalItems);

    return Row(
      children: [
        Expanded(
          child: Text(
            'Showing $start-$end of $totalItems',
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.52),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _paginationButton(
          icon: Icons.chevron_left_rounded,
          label: 'Previous page',
          enabled: page > 0,
          onTap: () => setState(() => _productsPage--),
        ),
        const SizedBox(width: 8),
        Container(
          constraints: const BoxConstraints(minWidth: 78),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F3EC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: deepPurple.withValues(alpha: 0.08)),
          ),
          child: Text(
            '${page + 1} / $totalPages',
            textAlign: TextAlign.center,
            style: GoogleFonts.spaceGrotesk(
              color: veryDarkPurple,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _paginationButton(
          icon: Icons.chevron_right_rounded,
          label: 'Next page',
          enabled: page < totalPages - 1,
          onTap: () => setState(() => _productsPage++),
        ),
      ],
    );
  }

  Widget _paginationButton({
    required IconData icon,
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: label,
      child: FilledButton(
        onPressed: enabled ? onTap : null,
        style: FilledButton.styleFrom(
          backgroundColor: deepPurple,
          disabledBackgroundColor: deepPurple.withValues(alpha: 0.16),
          foregroundColor: Colors.white,
          disabledForegroundColor: deepPurple.withValues(alpha: 0.42),
          minimumSize: const Size(42, 42),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Icon(icon, size: 22),
      ),
    );
  }

  Widget _productsTable(List<ProductCatalogProduct> products) {
    const columnWidths = <double>[270, 112, 126, 152, 166, 146, 112, 72];
    final tableWidth = columnWidths.fold<double>(0, (sum, item) => sum + item);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE8ECF2)),
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Scrollbar(
          controller: _productsHorizontalScrollController,
          thumbVisibility: true,
          trackVisibility: true,
          child: SingleChildScrollView(
            controller: _productsHorizontalScrollController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                children: [
                  _productsTableHeader(columnWidths),
                  ...List<Widget>.generate(products.length, (index) {
                    return _productsTableRow(
                      product: products[index],
                      columnWidths: columnWidths,
                      shaded: index.isOdd,
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _productsTableHeader(List<double> widths) {
    const columns = <({String label, String? sortKey})>[
      (label: 'Product', sortKey: 'name'),
      (label: 'Status', sortKey: 'status'),
      (label: 'SKU', sortKey: 'sku'),
      (label: 'Barcode', sortKey: 'barcode'),
      (label: 'Category', sortKey: 'category'),
      (label: 'Brand', sortKey: 'brand'),
      (label: 'Unit', sortKey: 'unit'),
      (label: 'Action', sortKey: null),
    ];

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Container(
        height: 48,
        decoration: const BoxDecoration(color: Color(0xFFF8FAFC)),
        child: Stack(
          children: [
            Row(
              children: List<Widget>.generate(columns.length, (index) {
                return _productHeaderCell(
                  columns[index].label,
                  widths[index],
                  sortKey: columns[index].sortKey,
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _productHeaderCell(String label, double width, {String? sortKey}) {
    final sortable = sortKey != null;
    final active = sortKey == _productsSortKey;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.spaceGrotesk(
              color: const Color(0xFF111827),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ),
        if (active) ...[
          const SizedBox(width: 5),
          Icon(
            _productsSortAscending
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 13,
            color: const Color(0xFF64748B),
          ),
        ],
      ],
    );

    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: sortable
              ? InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() {
                      if (_productsSortKey == sortKey) {
                        _productsSortAscending = !_productsSortAscending;
                      } else {
                        _productsSortKey = sortKey;
                        _productsSortAscending = true;
                      }
                      _productsPage = 0;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: content,
                  ),
                )
              : content,
        ),
      ),
    );
  }

  Widget _productsTableRow({
    required ProductCatalogProduct product,
    required List<double> columnWidths,
    required bool shaded,
  }) {
    return SizedBox(
      height: 76,
      child: Container(
        decoration: BoxDecoration(
          color: shaded ? const Color(0xFFFCFDFF) : Colors.white,
          border: Border(top: const BorderSide(color: Color(0xFFEFF2F6))),
        ),
        child: Row(
          children: [
            _productNameCell(product, columnWidths[0]),
            _productStatusCell(product.isActive, columnWidths[1]),
            _productTableCell(product.sku, columnWidths[2]),
            _productTableCell(product.barcode, columnWidths[3]),
            _productTableCell(product.categoryName, columnWidths[4]),
            _productTableCell(product.brandName, columnWidths[5]),
            _productTableCell(product.unitName, columnWidths[6]),
            _productActionCell(columnWidths[7]),
          ],
        ),
      ),
    );
  }

  Widget _productStatusCell(bool active, double width) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: _productStatusPill(active),
        ),
      ),
    );
  }

  Widget _productActionCell(double width) {
    return SizedBox(
      width: width,
      child: Center(
        child: Icon(
          Icons.more_horiz_rounded,
          color: const Color(0xFF94A3B8),
          size: 22,
        ),
      ),
    );
  }

  Widget _productNameCell(ProductCatalogProduct product, double width) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            _productThumbnail(product, size: 42),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF111827),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    product.description?.trim().isNotEmpty == true
                        ? product.description!.trim()
                        : product.categoryName?.trim().isNotEmpty == true
                        ? product.categoryName!.trim()
                        : 'Product catalog item',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: const Color(0xFF64748B),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _productTableCell(String? value, double width) {
    final text = value?.trim();
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Text(
          text == null || text.isEmpty ? '-' : text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            color: text == null || text.isEmpty
                ? const Color(0xFFCBD5E1)
                : const Color(0xFF475569),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _productThumbnail(ProductCatalogProduct product, {double size = 78}) {
    final imageUrls = _resolveProductImageUrls(product);
    final radius = size >= 80 ? 22.0 : 18.0;

    return _ProductImageTile(imageUrls: imageUrls, size: size, radius: radius);
  }

  List<String> _resolveProductImageUrls(ProductCatalogProduct product) {
    final urls = <String>[];
    final seen = <String>{};

    void addUrl(String? value) {
      final resolved = _resolveProductImageUrl(value);
      if (resolved == null || seen.contains(resolved)) return;
      seen.add(resolved);
      urls.add(resolved);
    }

    void addStorageFallback(String? value) {
      final raw = value?.trim();
      if (raw == null || raw.isEmpty) return;
      final uri = Uri.tryParse(raw);
      final path = uri?.path ?? raw;
      final storageIndex = path.indexOf('/storage/');
      if (storageIndex < 0) return;
      addUrl(path.substring(storageIndex + 1));
    }

    addUrl(product.imageUrl);
    addStorageFallback(product.imageUrl);
    addUrl(product.imagePath);

    return urls;
  }

  Widget _productStatusPill(bool active) {
    final color = active ? const Color(0xFF2DBE60) : const Color(0xFF8B5CF6);
    final background = active
        ? const Color(0xFFEAF8EF)
        : const Color(0xFFF2ECFF);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        active ? 'Active' : 'Inactive',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  String? _resolveProductImageUrl(String? imagePath) {
    final raw = imagePath?.trim();
    if (raw == null || raw.isEmpty) return null;

    final uri = Uri.tryParse(raw);
    if (uri != null && uri.hasScheme) {
      return _withProductImageRefreshToken(raw);
    }

    final normalized = raw
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^/+'), '');
    final baseUri = Uri.parse(ApiConstants.baseUrl);
    final publicPath = baseUri.path.replaceFirst(RegExp(r'/api/?$'), '');
    final basePublicUri = baseUri.replace(path: publicPath);
    final storagePath = normalized.startsWith('storage/')
        ? normalized
        : 'storage/$normalized';

    final resolvedUrl = basePublicUri
        .replace(
          path: [
            basePublicUri.path.replaceFirst(RegExp(r'/+$'), ''),
            storagePath,
          ].where((part) => part.isNotEmpty).join('/'),
        )
        .toString();
    return _withProductImageRefreshToken(resolvedUrl);
  }

  String _withProductImageRefreshToken(String url) {
    if (_productsImageRefreshToken == 0) return url;

    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    return uri
        .replace(
          queryParameters: {
            ...uri.queryParameters,
            'v': _productsImageRefreshToken.toString(),
          },
        )
        .toString();
  }

  Widget _registerProductsSection(bool mobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _panel(
          title: 'Register Products',
          subtitle:
              'Capture the core catalog information here. Pricing and receiving details can be completed later on the receive screen.',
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
                  'Choose the category, add optional barcode details, and save the general catalog details used throughout the app.',
                  style: GoogleFonts.inter(color: white80, height: 1.5),
                ),
                const SizedBox(height: 16),
                _registerActionField(
                  label: 'Barcode (optional)',
                  hint: _barcodeFieldHint,
                  icon: Icons.qr_code_scanner_rounded,
                  controller: _barcodeController,
                  onTap: _scanBarcodeWithCamera,
                  errorText: _productErrorText('barcode'),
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
          _registerSelectableField(
            label: 'Branch',
            hint: _isLoadingProductContext
                ? 'Loading branches'
                : 'Select branch',
            value: _selectedProductBranch?.displayLabel,
            icon: Icons.storefront_rounded,
            onTap: _pickProductBranch,
            enabled: !_isLoadingProductContext,
            errorText: _branchContextErrorText,
          ),
          _registerTextField(
            label: 'Product name',
            hint: 'Enter product name',
            controller: _productNameController,
            icon: Icons.inventory_2_rounded,
            errorText: _productErrorText('name'),
            onChanged: (_) => _clearProductFieldError('name'),
          ),
          _registerTextField(
            label: 'SKU / product code',
            hint: 'Enter internal SKU',
            controller: _skuController,
            icon: Icons.tag_rounded,
            errorText: _productErrorText('sku'),
            onChanged: (_) => _clearProductFieldError('sku'),
          ),
          _registerSelectableField(
            label: 'Category',
            hint: _selectedProductBranch == null
                ? 'Select branch first'
                : _isLoadingProductLookups
                ? 'Loading categories'
                : 'Select category',
            controller: _categoryController,
            icon: Icons.category_rounded,
            onTap: _pickCategory,
            onAdd: _selectedProductBranch == null || _isLoadingProductLookups
                ? null
                : _isCreatingAnyProductLookup
                ? null
                : _addNewCategory,
            addLabel: _isCreatingCategory ? 'Saving...' : 'Add category',
            addInProgress: _isCreatingCategory,
            enabled:
                _selectedProductBranch != null && !_isLoadingProductLookups,
            errorText: _productErrorText('category_id'),
          ),
          _registerSelectableField(
            label: 'Brand',
            hint: _selectedProductBranch == null
                ? 'Select branch first'
                : _isLoadingProductLookups
                ? 'Loading brands'
                : 'Select brand',
            controller: _brandController,
            icon: Icons.workspace_premium_rounded,
            onTap: _pickBrand,
            onAdd: _selectedProductBranch == null || _isLoadingProductLookups
                ? null
                : _isCreatingAnyProductLookup
                ? null
                : _addNewBrand,
            addLabel: _isCreatingBrand ? 'Saving...' : 'Add brand',
            addInProgress: _isCreatingBrand,
            enabled:
                _selectedProductBranch != null && !_isLoadingProductLookups,
            errorText: _productErrorText('brand_id'),
          ),
          _registerSelectableField(
            label: 'Unit of measure',
            hint: _selectedProductBranch == null
                ? 'Select branch first'
                : _isLoadingProductLookups
                ? 'Loading units'
                : 'Select unit of measure',
            controller: _unitController,
            icon: Icons.straighten_rounded,
            onTap: _pickUnitOfMeasure,
            onAdd: _selectedProductBranch == null || _isLoadingProductLookups
                ? null
                : _isCreatingAnyProductLookup
                ? null
                : _addNewUnitOfMeasure,
            addLabel: _isCreatingUnit ? 'Saving...' : 'Add unit',
            addInProgress: _isCreatingUnit,
            enabled:
                _selectedProductBranch != null && !_isLoadingProductLookups,
            errorText: _productErrorText('unit_id'),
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
              onChanged: (_) => _clearProductFieldError('description'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickBrand() async {
    if (_selectedProductBranch == null) {
      _showTransientMessage('Select a branch first.');
      return;
    }

    final selectedBrand = await _showSelectableOptionSheet<ProductLookupOption>(
      searchHint: 'Search brand',
      options: _brandOptions,
      currentValue: _brandController.text,
      enableSearch: true,
      addLabel: 'Add brand',
      onAddNew: _isCreatingAnyProductLookup ? null : _addNewBrand,
      itemLabelBuilder: (item) => item.displayLabel,
      itemSearchLabelBuilder: (item) =>
          '${item.name} ${item.shortName ?? ''}'.trim(),
    );

    if (selectedBrand == null) return;
    setState(() {
      _selectedBrandOption = selectedBrand;
      _brandController.text = selectedBrand.displayLabel;
      _productFieldErrors = _withoutProductErrors(const ['brand_id']);
    });
  }

  Future<void> _pickCategory() async {
    if (_selectedProductBranch == null) {
      _showTransientMessage('Select a branch first.');
      return;
    }

    final selectedCategory =
        await _showSelectableOptionSheet<ProductLookupOption>(
          searchHint: 'Search category',
          options: _categoryOptions,
          currentValue: _selectedCategoryOption?.displayLabel ?? '',
          enableSearch: true,
          addLabel: 'Add category',
          onAddNew: _isCreatingAnyProductLookup ? null : _addNewCategory,
          itemLabelBuilder: (item) => item.displayLabel,
          itemSearchLabelBuilder: (item) =>
              '${item.name} ${item.slug ?? ''}'.trim(),
        );

    if (selectedCategory == null) return;
    setState(() {
      _selectedCategoryOption = selectedCategory;
      _categoryController.text = selectedCategory.displayLabel;
      _productFieldErrors = _withoutProductErrors(const ['category_id']);
    });
  }

  Future<void> _pickUnitOfMeasure() async {
    if (_selectedProductBranch == null) {
      _showTransientMessage('Select a branch first.');
      return;
    }

    final selectedUnit = await _showSelectableOptionSheet<ProductLookupOption>(
      searchHint: 'Search unit of measure',
      options: _unitOptions,
      currentValue: _unitController.text,
      enableSearch: true,
      addLabel: 'Add unit',
      onAddNew: _isCreatingAnyProductLookup ? null : _addNewUnitOfMeasure,
      itemLabelBuilder: (item) => item.displayLabel,
      itemSearchLabelBuilder: (item) =>
          '${item.name} ${item.shortName ?? ''}'.trim(),
    );

    if (selectedUnit == null) return;
    setState(() {
      _selectedUnitOption = selectedUnit;
      _unitController.text = selectedUnit.displayLabel;
      _productFieldErrors = _withoutProductErrors(const ['unit_id']);
    });
  }

  Future<T?> _showSelectableOptionSheet<T>({
    required String searchHint,
    required List<T> options,
    required String currentValue,
    required bool enableSearch,
    required String Function(T item) itemLabelBuilder,
    String Function(T item)? itemSearchLabelBuilder,
    String? addLabel,
    Future<T?> Function()? onAddNew,
  }) async {
    final searchController = TextEditingController();
    var query = '';
    final showAddAction = addLabel != null && onAddNew != null;

    try {
      return await showModalBottomSheet<T>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          final mediaQuery = MediaQuery.of(sheetContext);
          final mobileDialog = mediaQuery.size.width < 480;
          final availableHeight =
              mediaQuery.size.height -
              mediaQuery.viewInsets.bottom -
              (mobileDialog ? 24 : 32);
          return StatefulBuilder(
            builder: (context, setSheetState) {
              final normalizedQuery = query.trim().toLowerCase();
              final filteredOptions = options.where((option) {
                final searchableValue =
                    (itemSearchLabelBuilder?.call(option) ??
                            itemLabelBuilder(option))
                        .toLowerCase();
                if (normalizedQuery.isEmpty) return true;
                return searchableValue.contains(normalizedQuery);
              }).toList();

              return Padding(
                padding: EdgeInsets.only(
                  left: mobileDialog ? 12 : 16,
                  right: mobileDialog ? 12 : 16,
                  bottom:
                      mediaQuery.viewInsets.bottom + (mobileDialog ? 12 : 16),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: mobileDialog ? 280 : 320,
                      maxHeight: availableHeight.clamp(260.0, 520.0),
                    ),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        mobileDialog ? 14 : 18,
                        mobileDialog ? 12 : 14,
                        mobileDialog ? 14 : 18,
                        mobileDialog ? 14 : 18,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCF8F1),
                        borderRadius: BorderRadius.circular(
                          mobileDialog ? 24 : 28,
                        ),
                        border: Border.all(
                          color: deepPurple.withValues(alpha: 0.08),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Center(
                              child: Container(
                                width: 46,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: Colors.black12,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            SizedBox(height: mobileDialog ? 8 : 12),
                            SizedBox(
                              width: double.infinity,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (showAddAction)
                                    Center(
                                      child: FilledButton.icon(
                                        onPressed: () async {
                                          FocusScope.of(sheetContext).unfocus();
                                          Navigator.of(sheetContext).pop();
                                          await Future<void>.delayed(
                                            const Duration(milliseconds: 240),
                                          );
                                          if (!mounted) return;
                                          await onAddNew.call();
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: deepPurple,
                                          foregroundColor: Colors.white,
                                          padding: EdgeInsets.symmetric(
                                            horizontal: mobileDialog ? 14 : 18,
                                            vertical: mobileDialog ? 10 : 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                        ),
                                        icon: Icon(
                                          Icons.add_rounded,
                                          size: mobileDialog ? 14 : 16,
                                        ),
                                        label: Text(
                                          addLabel,
                                          style: GoogleFonts.spaceGrotesk(
                                            fontSize: mobileDialog ? 11 : 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: InkWell(
                                      onTap: () =>
                                          Navigator.of(sheetContext).pop(),
                                      borderRadius: BorderRadius.circular(999),
                                      child: Container(
                                        width: mobileDialog ? 34 : 38,
                                        height: mobileDialog ? 34 : 38,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: deepPurple.withValues(
                                              alpha: 0.08,
                                            ),
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.close_rounded,
                                          color: veryDarkPurple.withValues(
                                            alpha: 0.75,
                                          ),
                                          size: mobileDialog ? 18 : 20,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: mobileDialog ? 6 : 8),
                            Text(
                              showAddAction
                                  ? 'Search, choose, or add a new item.'
                                  : 'Search and choose an item for this branch.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                color: veryDarkPurple.withValues(alpha: 0.48),
                                fontSize: mobileDialog ? 11 : 12,
                              ),
                            ),
                            if (enableSearch) ...[
                              SizedBox(height: mobileDialog ? 10 : 14),
                              SizedBox(
                                width: double.infinity,
                                child: TextField(
                                  controller: searchController,
                                  onChanged: (value) {
                                    setSheetState(() => query = value);
                                  },
                                  decoration: _registerInputDecoration(
                                    hint: searchHint,
                                    icon: Icons.search_rounded,
                                    accent: deepPurple,
                                  ).copyWith(fillColor: Colors.white),
                                ),
                              ),
                            ],
                            SizedBox(height: mobileDialog ? 10 : 14),
                            SizedBox(
                              width: double.infinity,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: (availableHeight * 0.42).clamp(
                                    132.0,
                                    mobileDialog ? 280.0 : 340.0,
                                  ),
                                ),
                                child: filteredOptions.isEmpty
                                    ? Container(
                                        width: double.infinity,
                                        padding: EdgeInsets.all(
                                          mobileDialog ? 14 : 18,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          border: Border.all(
                                            color: deepPurple.withValues(
                                              alpha: 0.08,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          showAddAction
                                              ? 'No matching options yet. Use Add new to create one.'
                                              : 'No matching options are available for this branch yet.',
                                          style: GoogleFonts.inter(
                                            color: veryDarkPurple.withValues(
                                              alpha: 0.55,
                                            ),
                                            fontSize: mobileDialog ? 11 : 12,
                                            height: 1.4,
                                          ),
                                        ),
                                      )
                                    : ListView.separated(
                                        shrinkWrap: true,
                                        itemCount: filteredOptions.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(height: 8),
                                        itemBuilder: (context, index) {
                                          final option = filteredOptions[index];
                                          final label = itemLabelBuilder(
                                            option,
                                          );
                                          final selected =
                                              label == currentValue;
                                          return Material(
                                            color: selected
                                                ? deepPurple.withValues(
                                                    alpha: 0.09,
                                                  )
                                                : Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            child: ListTile(
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                    horizontal: mobileDialog
                                                        ? 12
                                                        : 14,
                                                    vertical: mobileDialog
                                                        ? 0
                                                        : 2,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                side: BorderSide(
                                                  color: selected
                                                      ? deepPurple.withValues(
                                                          alpha: 0.18,
                                                        )
                                                      : deepPurple.withValues(
                                                          alpha: 0.06,
                                                        ),
                                                ),
                                              ),
                                              leading: Container(
                                                width: mobileDialog ? 30 : 34,
                                                height: mobileDialog ? 30 : 34,
                                                decoration: BoxDecoration(
                                                  color: selected
                                                      ? deepPurple.withValues(
                                                          alpha: 0.14,
                                                        )
                                                      : vibrantOrange
                                                            .withValues(
                                                              alpha: 0.12,
                                                            ),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: Icon(
                                                  selected
                                                      ? Icons.check_rounded
                                                      : Icons.sell_rounded,
                                                  color: selected
                                                      ? deepPurple
                                                      : vibrantOrange,
                                                  size: mobileDialog ? 16 : 18,
                                                ),
                                              ),
                                              title: Text(
                                                label,
                                                style: GoogleFonts.spaceGrotesk(
                                                  color: veryDarkPurple,
                                                  fontSize: mobileDialog
                                                      ? 13
                                                      : 14,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              trailing: Icon(
                                                Icons.chevron_right_rounded,
                                                color: Colors.black26,
                                                size: mobileDialog ? 18 : 20,
                                              ),
                                              onTap: () => Navigator.of(
                                                sheetContext,
                                              ).pop(option),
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
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      searchController.dispose();
    }
  }

  Future<ProductLookupOption?> _addNewCategory() async {
    final branch = _selectedProductBranch;
    if (branch == null) {
      _showTransientMessage('Select a branch first.');
      return null;
    }

    final input = await _promptLookupInput(
      title: 'Add new category',
      primaryLabel: 'Category name',
      primaryHint: 'eg Soft Drinks',
      descriptionHint: 'Optional description',
    );
    if (input == null) return null;

    setState(() => _isCreatingCategory = true);
    final result = await _productCatalogService.createCategory(
      branchReference: branch.branchReference,
      name: input.name,
      description: input.description,
    );
    if (!mounted) return null;

    setState(() => _isCreatingCategory = false);
    if (!result.success || result.data == null) {
      setState(() {
        _productFieldErrors = result.errors;
      });
      return null;
    }

    final item = result.data!;
    setState(() {
      _categoryOptions = _mergeLookupOptions(_categoryOptions, item);
      _selectedCategoryOption = item;
      _categoryController.text = item.displayLabel;
      _productFieldErrors = _withoutProductErrors(const ['category_id']);
    });
    await _showProductActionDialog(
      title: 'Category added successfully',
      message: result.message,
    );
    return item;
  }

  Future<ProductLookupOption?> _addNewBrand() async {
    final branch = _selectedProductBranch;
    if (branch == null) {
      _showTransientMessage('Select a branch first.');
      return null;
    }

    final input = await _promptLookupInput(
      title: 'Add new brand',
      primaryLabel: 'Brand name',
      primaryHint: 'eg Coca-Cola',
      descriptionHint: 'Optional description',
    );
    if (input == null) return null;

    setState(() => _isCreatingBrand = true);
    final result = await _productCatalogService.createBrand(
      branchReference: branch.branchReference,
      name: input.name,
      description: input.description,
    );
    if (!mounted) return null;

    setState(() => _isCreatingBrand = false);
    if (!result.success || result.data == null) {
      setState(() {
        _productFieldErrors = result.errors;
      });
      return null;
    }

    final item = result.data!;
    setState(() {
      _brandOptions = _mergeLookupOptions(_brandOptions, item);
      _selectedBrandOption = item;
      _brandController.text = item.displayLabel;
      _productFieldErrors = _withoutProductErrors(const ['brand_id']);
    });
    await _showProductActionDialog(
      title: 'Brand added successfully',
      message: result.message,
    );
    return item;
  }

  Future<ProductLookupOption?> _addNewUnitOfMeasure() async {
    final branch = _selectedProductBranch;
    if (branch == null) {
      _showTransientMessage('Select a branch first.');
      return null;
    }

    final input = await _promptLookupInput(
      title: 'Add new unit of measure',
      primaryLabel: 'Unit name',
      primaryHint: 'eg kg',
      secondaryLabel: 'Short name',
      secondaryHint: 'eg kg',
      descriptionHint: 'Optional description',
    );
    if (input == null || input.shortName == null) return null;

    setState(() => _isCreatingUnit = true);
    final result = await _productCatalogService.createUnit(
      branchReference: branch.branchReference,
      name: input.name,
      shortName: input.shortName!,
      description: input.description,
    );
    if (!mounted) return null;

    setState(() => _isCreatingUnit = false);
    if (!result.success || result.data == null) {
      setState(() {
        _productFieldErrors = result.errors;
      });
      return null;
    }

    final item = result.data!;
    setState(() {
      _unitOptions = _mergeLookupOptions(_unitOptions, item);
      _selectedUnitOption = item;
      _unitController.text = item.displayLabel;
      _productFieldErrors = _withoutProductErrors(const ['unit_id']);
    });
    await _showProductActionDialog(
      title: 'Unit added successfully',
      message: result.message,
    );
    return item;
  }

  Future<_LookupInput?> _promptLookupInput({
    required String title,
    required String primaryLabel,
    required String primaryHint,
    String? secondaryLabel,
    String? secondaryHint,
    String? descriptionHint,
  }) async {
    final primaryController = TextEditingController();
    final secondaryController = TextEditingController();
    final descriptionController = TextEditingController();
    String? primaryError;
    String? secondaryError;

    try {
      return await showDialog<_LookupInput>(
        context: context,
        useRootNavigator: true,
        builder: (dialogContext) {
          final mediaQuery = MediaQuery.of(dialogContext);
          final mobileDialog = mediaQuery.size.width < 480;
          final maxDialogHeight =
              mediaQuery.size.height -
              mediaQuery.viewInsets.bottom -
              (mobileDialog ? 48 : 64);
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: EdgeInsets.symmetric(
                  horizontal: mobileDialog ? 14 : 22,
                  vertical: mobileDialog ? 18 : 24,
                ),
                child: AnimatedPadding(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: EdgeInsets.only(
                    bottom: mediaQuery.viewInsets.bottom,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: mobileDialog ? 300 : 360,
                      maxHeight: maxDialogHeight.clamp(
                        260.0,
                        mediaQuery.size.height * 0.82,
                      ),
                    ),
                    child: Container(
                      padding: EdgeInsets.all(mobileDialog ? 14 : 18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCF8F1),
                        borderRadius: BorderRadius.circular(
                          mobileDialog ? 22 : 24,
                        ),
                        border: Border.all(
                          color: deepPurple.withValues(alpha: 0.08),
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 28,
                            offset: Offset(0, 16),
                          ),
                        ],
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.spaceGrotesk(
                                      color: veryDarkPurple,
                                      fontSize: mobileDialog ? 16 : 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                SizedBox(width: mobileDialog ? 10 : 12),
                                InkWell(
                                  onTap: () =>
                                      Navigator.of(dialogContext).pop(),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    width: mobileDialog ? 32 : 36,
                                    height: mobileDialog ? 32 : 36,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: deepPurple.withValues(
                                          alpha: 0.08,
                                        ),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      color: veryDarkPurple.withValues(
                                        alpha: 0.75,
                                      ),
                                      size: mobileDialog ? 18 : 20,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: mobileDialog ? 6 : 10),
                            Text(
                              'This creates a new branch-specific option for the register screen.',
                              style: GoogleFonts.inter(
                                color: veryDarkPurple.withValues(alpha: 0.55),
                                fontSize: mobileDialog ? 11 : 12,
                                height: 1.45,
                              ),
                            ),
                            SizedBox(height: mobileDialog ? 12 : 14),
                            Text(
                              primaryLabel,
                              style: GoogleFonts.inter(
                                color: veryDarkPurple,
                                fontWeight: FontWeight.w700,
                                fontSize: mobileDialog ? 12 : 13,
                              ),
                            ),
                            SizedBox(height: mobileDialog ? 8 : 10),
                            TextField(
                              controller: primaryController,
                              autofocus: true,
                              textCapitalization: TextCapitalization.words,
                              decoration: _registerInputDecoration(
                                hint: primaryHint,
                                icon: Icons.sell_rounded,
                                accent: deepPurple,
                                errorText: primaryError,
                              ).copyWith(fillColor: Colors.white),
                              style: GoogleFonts.inter(color: veryDarkPurple),
                            ),
                            if (secondaryLabel != null &&
                                secondaryHint != null) ...[
                              SizedBox(height: mobileDialog ? 12 : 14),
                              Text(
                                secondaryLabel,
                                style: GoogleFonts.inter(
                                  color: veryDarkPurple,
                                  fontWeight: FontWeight.w700,
                                  fontSize: mobileDialog ? 12 : 13,
                                ),
                              ),
                              SizedBox(height: mobileDialog ? 8 : 10),
                              TextField(
                                controller: secondaryController,
                                textCapitalization: TextCapitalization.none,
                                decoration: _registerInputDecoration(
                                  hint: secondaryHint,
                                  icon: Icons.short_text_rounded,
                                  accent: deepPurple,
                                  errorText: secondaryError,
                                ).copyWith(fillColor: Colors.white),
                                style: GoogleFonts.inter(color: veryDarkPurple),
                              ),
                            ],
                            if (descriptionHint != null) ...[
                              SizedBox(height: mobileDialog ? 12 : 14),
                              Text(
                                'Description',
                                style: GoogleFonts.inter(
                                  color: veryDarkPurple,
                                  fontWeight: FontWeight.w700,
                                  fontSize: mobileDialog ? 12 : 13,
                                ),
                              ),
                              SizedBox(height: mobileDialog ? 8 : 10),
                              TextField(
                                controller: descriptionController,
                                maxLines: 3,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: _registerInputDecoration(
                                  hint: descriptionHint,
                                  icon: Icons.notes_rounded,
                                  accent: deepPurple,
                                ).copyWith(fillColor: Colors.white),
                                style: GoogleFonts.inter(color: veryDarkPurple),
                              ),
                            ],
                            SizedBox(height: mobileDialog ? 12 : 14),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        Navigator.of(dialogContext).pop(),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: veryDarkPurple,
                                      side: BorderSide(
                                        color: deepPurple.withValues(
                                          alpha: 0.12,
                                        ),
                                      ),
                                      padding: EdgeInsets.symmetric(
                                        vertical: mobileDialog ? 11 : 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: Text(
                                      'Cancel',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: mobileDialog ? 11 : 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: mobileDialog ? 8 : 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () {
                                      final primaryValue = primaryController
                                          .text
                                          .trim();
                                      final secondaryValue = secondaryController
                                          .text
                                          .trim();

                                      setDialogState(() {
                                        primaryError = primaryValue.isEmpty
                                            ? 'This field is required.'
                                            : null;
                                        secondaryError =
                                            secondaryLabel != null &&
                                                secondaryValue.isEmpty
                                            ? 'This field is required.'
                                            : null;
                                      });

                                      if (primaryValue.isEmpty ||
                                          (secondaryLabel != null &&
                                              secondaryValue.isEmpty)) {
                                        return;
                                      }

                                      FocusScope.of(dialogContext).unfocus();
                                      Navigator.of(dialogContext).pop(
                                        _LookupInput(
                                          name: primaryValue,
                                          shortName: secondaryValue.isEmpty
                                              ? null
                                              : secondaryValue,
                                          description:
                                              descriptionController.text
                                                  .trim()
                                                  .isEmpty
                                              ? null
                                              : descriptionController.text
                                                    .trim(),
                                        ),
                                      );
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: deepPurple,
                                      foregroundColor: Colors.white,
                                      padding: EdgeInsets.symmetric(
                                        vertical: mobileDialog ? 11 : 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: Text(
                                      'Save',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: mobileDialog ? 11 : 12,
                                        fontWeight: FontWeight.w700,
                                      ),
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
        },
      );
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      primaryController.dispose();
      secondaryController.dispose();
      descriptionController.dispose();
    }
  }

  List<ProductLookupOption> _mergeLookupOptions(
    List<ProductLookupOption> existing,
    ProductLookupOption added,
  ) {
    final merged = <int, ProductLookupOption>{
      for (final item in existing) item.id: item,
      added.id: added,
    };

    final values = merged.values.toList()
      ..sort(
        (a, b) => a.displayLabel.toLowerCase().compareTo(
          b.displayLabel.toLowerCase(),
        ),
      );
    return values;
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
            'Capture a clean product image or choose one from the gallery so it looks polished in POS and inventory views.',
            style: GoogleFonts.inter(
              color: veryDarkPurple.withValues(alpha: 0.55),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: deepPurple.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: deepPurple.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.center_focus_strong_rounded,
                    color: deepPurple,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _supportsFocusedProductCamera
                        ? 'The focus camera opens with a product frame. On iPhone you can tap the product to lift it out, then fine-tune the crop before saving.'
                        : 'After capture, center the product inside the focus frame so the background is cropped away.',
                    style: GoogleFonts.inter(
                      color: veryDarkPurple.withValues(alpha: 0.65),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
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
                label: _supportsFocusedProductCamera
                    ? 'Focused Camera'
                    : _supportsNativeCameraCapture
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
          const SizedBox(height: 16),
          _productRegisterActions(),
        ],
      ),
    );
  }

  Widget _productRegisterActions() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        FilledButton.icon(
          onPressed:
              _isSubmittingProduct ||
                  _isLoadingProductContext ||
                  _isLoadingProductLookups
              ? null
              : _submitProduct,
          style: FilledButton.styleFrom(
            backgroundColor: deepPurple,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: _isSubmittingProduct
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Icon(Icons.save_rounded),
          label: Text(
            _isSubmittingProduct ? 'Saving...' : 'Save product',
            style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700),
          ),
        ),
        OutlinedButton.icon(
          onPressed: _isSubmittingProduct ? null : _resetProductRegisterForm,
          style: OutlinedButton.styleFrom(
            foregroundColor: veryDarkPurple,
            side: BorderSide(color: deepPurple.withValues(alpha: 0.16)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(
            'Clear form',
            style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _registerTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? errorText,
    ValueChanged<String>? onChanged,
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
          onChanged: onChanged,
          decoration: _registerInputDecoration(
            hint: hint,
            icon: icon,
            accent: deepPurple,
            errorText: errorText,
          ),
          style: GoogleFonts.inter(color: veryDarkPurple),
        ),
      ],
    );
  }

  Widget _registerSelectableField({
    required String label,
    required String hint,
    TextEditingController? controller,
    String? value,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onAdd,
    String? addLabel,
    bool addInProgress = false,
    String? errorText,
    bool enabled = true,
  }) {
    final showAddButton = addLabel != null && (onAdd != null || addInProgress);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: veryDarkPurple,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            if (showAddButton)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 122),
                child: TextButton.icon(
                  onPressed: addInProgress ? null : onAdd,
                  style: TextButton.styleFrom(
                    foregroundColor: deepPurple,
                    backgroundColor: deepPurple.withValues(alpha: 0.06),
                    disabledForegroundColor: deepPurple,
                    disabledBackgroundColor: deepPurple.withValues(alpha: 0.06),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: addInProgress
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              deepPurple,
                            ),
                          ),
                        )
                      : const Icon(Icons.add_rounded, size: 16),
                  label: Text(
                    addLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          initialValue: controller == null ? value : null,
          readOnly: true,
          onTap: enabled ? onTap : null,
          enabled: enabled,
          decoration:
              _registerInputDecoration(
                hint: hint,
                icon: icon,
                accent: deepPurple,
                errorText: errorText,
              ).copyWith(
                fillColor: const Color(0xFFFFFCF7),
                suffixIcon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: enabled
                      ? deepPurple
                      : deepPurple.withValues(alpha: 0.35),
                ),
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

  // ignore: unused_element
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
    String? errorText,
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
            errorText: errorText,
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
    String? errorText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
        color: veryDarkPurple.withValues(alpha: 0.38),
      ),
      prefixIcon: Icon(icon, color: accent),
      errorText: errorText,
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
      return Padding(
        padding: const EdgeInsets.all(10),
        child: Image.memory(
          _productPhotoBytes!,
          fit: BoxFit.contain,
          width: double.infinity,
          height: double.infinity,
        ),
      );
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
          _supportsFocusedProductCamera
              ? 'Use the focused camera or gallery to attach the product image.'
              : 'Use camera or gallery to attach the product image.',
          style: GoogleFonts.inter(
            color: veryDarkPurple.withValues(alpha: 0.45),
          ),
        ),
      ],
    );
  }

  Widget _productPictureClearBackgroundTip() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F3EC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: deepPurple.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.crop_square_rounded,
                  color: deepPurple.withValues(alpha: 0.18),
                  size: 30,
                ),
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: vibrantOrange,
                  size: 18,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Use a clear background',
                  style: GoogleFonts.spaceGrotesk(
                    color: veryDarkPurple,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Place the product on a plain surface with good light. Remove BG is optional after the image opens.',
                  style: GoogleFonts.inter(
                    color: veryDarkPurple.withValues(alpha: 0.58),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
        useRootNavigator: true,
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
      useRootNavigator: true,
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
      _productFieldErrors = _withoutProductErrors(const ['barcode']);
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
        useRootNavigator: true,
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
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _productPictureClearBackgroundTip(),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: const Icon(
                      Icons.camera_alt_rounded,
                      color: deepPurple,
                    ),
                    title: Text(
                      _supportsFocusedProductCamera
                          ? 'Use focused camera'
                          : 'Take photo',
                    ),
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
        useRootNavigator: true,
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
                _productPictureClearBackgroundTip(),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_rounded,
                    color: deepPurple,
                  ),
                  title: Text(
                    _supportsFocusedProductCamera
                        ? 'Use focused camera'
                        : 'Take photo',
                  ),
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

    if (_supportsFocusedProductCamera) {
      final focusedBytes = await Navigator.of(context, rootNavigator: true)
          .push<Uint8List>(
            MaterialPageRoute(
              builder: (_) => const ProductCameraCaptureScreen(),
            ),
          );
      if (!mounted || focusedBytes == null) return;
      _saveProductPhoto(
        focusedBytes,
        label: 'Focused camera capture',
        fileName: 'focused-product.jpg',
      );
      return;
    }

    await _pickProductImageFromSource(ImageSource.camera);
  }

  Future<void> _pickProductImageFromGallery() async {
    await _pickProductImageFromSource(ImageSource.gallery);
  }

  void _saveProductPhoto(
    Uint8List bytes, {
    required String label,
    String? fileName,
  }) {
    setState(() {
      _productPhotoBytes = bytes;
      _productPhotoLabel = label;
      _productPhotoFileName = fileName ?? label;
    });
  }

  Future<void> _pickProductImageFromSource(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (file == null || !mounted) return;

      final navigator = Navigator.of(context, rootNavigator: true);
      final bytes = await file.readAsBytes();
      final croppedBytes = await navigator.push<Uint8List>(
        MaterialPageRoute(
          builder: (_) => ProductImageFocusCropScreen(imageBytes: bytes),
        ),
      );
      if (!mounted || croppedBytes == null) return;

      _saveProductPhoto(
        croppedBytes,
        label: source == ImageSource.camera ? 'Camera capture' : file.name,
        fileName: file.name,
      );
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
    String? value;
    try {
      value = await showDialog<String>(
        context: context,
        useRootNavigator: true,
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
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      controller.dispose();
    }
    if (!mounted || value == null || value.isEmpty) return null;

    return value;
  }

  Future<void> _enterBarcodeManually() async {
    final value = await _promptManualBarcode();
    if (!mounted || value == null || value.isEmpty) return;

    setState(() {
      _barcodeController.text = value;
      _productFieldErrors = _withoutProductErrors(const ['barcode']);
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

class _AnimatedMapDot extends StatefulWidget {
  const _AnimatedMapDot({required this.color, required this.active});

  final Color color;
  final bool active;

  @override
  State<_AnimatedMapDot> createState() => _AnimatedMapDotState();
}

class _FabricTexturePainter extends CustomPainter {
  const _FabricTexturePainter({this.onDark = false});

  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    final lineColor = onDark
        ? Colors.white.withValues(alpha: 0.12)
        : veryDarkPurple.withValues(alpha: 0.1);
    final crossColor = onDark
        ? Colors.white.withValues(alpha: 0.06)
        : veryDarkPurple.withValues(alpha: 0.055);
    final dotColor = onDark
        ? Colors.white.withValues(alpha: 0.16)
        : veryDarkPurple.withValues(alpha: 0.16);

    final diagonalPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.55;
    for (double x = -size.height; x < size.width; x += 6) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        diagonalPaint,
      );
    }

    final crossPaint = Paint()
      ..color = crossColor
      ..strokeWidth = 0.5;
    for (double x = 0; x < size.width + size.height; x += 10) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x - size.height, size.height),
        crossPaint,
      );
    }

    final dotPaint = Paint()..color = dotColor;
    for (double y = 2; y < size.height; y += 5) {
      final offset = (y ~/ 5).isEven ? 0.0 : 2.5;
      for (double x = offset; x < size.width; x += 5) {
        canvas.drawCircle(Offset(x, y), 0.38, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FabricTexturePainter oldDelegate) {
    return oldDelegate.onDark != onDark;
  }
}

class _ProductImageTile extends StatefulWidget {
  const _ProductImageTile({
    required this.imageUrls,
    required this.size,
    required this.radius,
  });

  final List<String> imageUrls;
  final double size;
  final double radius;

  @override
  State<_ProductImageTile> createState() => _ProductImageTileState();
}

class _ProductImageTileState extends State<_ProductImageTile> {
  int _imageIndex = 0;
  String? _scheduledFallbackUrl;
  String? _visibleImageUrl;
  String? _loadingImageUrl;
  late String _imageSignature = widget.imageUrls.join('\n');

  @override
  void initState() {
    super.initState();
    _visibleImageUrl = _currentImageUrl;
  }

  @override
  void didUpdateWidget(covariant _ProductImageTile oldWidget) {
    super.didUpdateWidget(oldWidget);

    final nextSignature = widget.imageUrls.join('\n');
    if (nextSignature != _imageSignature) {
      _imageSignature = nextSignature;
      _imageIndex = 0;
      _scheduledFallbackUrl = null;
      _prepareNextVisibleImage(_currentImageUrl);
    }
  }

  String? get _currentImageUrl {
    if (widget.imageUrls.isEmpty) return null;
    final safeIndex = _imageIndex.clamp(0, widget.imageUrls.length - 1).toInt();
    return widget.imageUrls[safeIndex];
  }

  void _prepareNextVisibleImage(String? nextUrl) {
    if (nextUrl == _visibleImageUrl) return;
    _loadingImageUrl = null;

    if (nextUrl == null || _visibleImageUrl == null) {
      _visibleImageUrl = nextUrl;
      return;
    }

    _loadingImageUrl = nextUrl;
  }

  void _showNextImage(String failedUrl) {
    if (_imageIndex >= widget.imageUrls.length - 1) return;
    if (_scheduledFallbackUrl == failedUrl) return;

    _scheduledFallbackUrl = failedUrl;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scheduledFallbackUrl != failedUrl) return;
      setState(() {
        _imageIndex += 1;
        _prepareNextVisibleImage(_currentImageUrl);
        _scheduledFallbackUrl = null;
      });
    });
  }

  void _handleReplacementImageError(String failedUrl) {
    if (_scheduledFallbackUrl == failedUrl) return;

    _scheduledFallbackUrl = failedUrl;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scheduledFallbackUrl != failedUrl) return;

      setState(() {
        if (_loadingImageUrl == failedUrl &&
            _imageIndex < widget.imageUrls.length - 1) {
          _imageIndex += 1;
          _loadingImageUrl = null;
          _prepareNextVisibleImage(_currentImageUrl);
        } else if (_loadingImageUrl == failedUrl) {
          _visibleImageUrl = failedUrl;
          _loadingImageUrl = null;
        }
        _scheduledFallbackUrl = null;
      });
    });
  }

  void _swapInLoadedImage(String imageUrl) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _loadingImageUrl != imageUrl) return;
      setState(() {
        _visibleImageUrl = imageUrl;
        _loadingImageUrl = null;
      });
    });
  }

  Widget _placeholder(IconData icon) {
    return Center(
      child: Icon(
        icon,
        size: widget.size * 0.42,
        color: deepPurple.withValues(alpha: 0.42),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImages = widget.imageUrls.isNotEmpty;
    final imageUrl = hasImages ? _visibleImageUrl ?? _currentImageUrl : null;
    final tile = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: const Color(0xFFF7F2EA),
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: deepPurple.withValues(alpha: 0.08)),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageUrl == null && _loadingImageUrl == null
          ? _placeholder(Icons.inventory_2_rounded)
          : Stack(
              fit: StackFit.expand,
              children: [
                if (imageUrl != null) _networkProductImage(imageUrl),
                if (_loadingImageUrl != null)
                  Opacity(
                    opacity: 0,
                    child: _networkProductImage(
                      _loadingImageUrl!,
                      swapWhenReady: true,
                    ),
                  ),
              ],
            ),
    );

    return tile;
  }

  Widget _networkProductImage(String imageUrl, {bool swapWhenReady = false}) {
    return Image.network(
      imageUrl,
      key: ValueKey('${swapWhenReady ? 'loading' : 'visible'}-$imageUrl'),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (swapWhenReady && (wasSynchronouslyLoaded || frame != null)) {
          _swapInLoadedImage(imageUrl);
        }
        return child;
      },
      errorBuilder: (_, __, ___) {
        if (swapWhenReady) {
          _handleReplacementImageError(imageUrl);
        } else {
          _showNextImage(imageUrl);
        }
        return swapWhenReady
            ? const SizedBox.shrink()
            : _placeholder(
                _imageIndex < widget.imageUrls.length - 1
                    ? Icons.image_search_rounded
                    : Icons.broken_image_rounded,
              );
      },
    );
  }
}

class _AnimatedMapDotState extends State<_AnimatedMapDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final outerSize = widget.active ? 34 + (t * 10) : 28 + (t * 8);
        final innerSize = widget.active ? 16 : 13;

        return SizedBox(
          width: 48,
          height: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: outerSize,
                height: outerSize,
                decoration: BoxDecoration(
                  color: widget.color.withValues(
                    alpha: widget.active ? 0.16 + (0.1 * (1 - t)) : 0.1,
                  ),
                  shape: BoxShape.circle,
                ),
              ),
              Container(
                width: innerSize.toDouble(),
                height: innerSize.toDouble(),
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LookupInput {
  const _LookupInput({required this.name, this.shortName, this.description});

  final String name;
  final String? shortName;
  final String? description;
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
