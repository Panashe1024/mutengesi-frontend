import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';
import '../models/product_catalog_models.dart';
import 'auth_service.dart';

class ProductCatalogService {
  ProductCatalogService({AuthService? authService})
    : _authService = authService ?? AuthService();

  final AuthService _authService;

  Future<ProductApiResult<List<ProductBranchOption>>> fetchBranches() async {
    final branchResult = await _sendAuthorizedRequest(
      method: 'GET',
      url: ApiConstants.branches,
    );
    final directBranches = _extractBranches(branchResult.data);
    if (branchResult.success && directBranches.isNotEmpty) {
      return ProductApiResult<List<ProductBranchOption>>(
        success: true,
        message: branchResult.message,
        data: directBranches,
        errors: branchResult.errors,
        statusCode: branchResult.statusCode,
      );
    }

    if (branchResult.statusCode == 401) {
      return ProductApiResult<List<ProductBranchOption>>(
        success: false,
        message: branchResult.message,
        errors: branchResult.errors,
        statusCode: branchResult.statusCode,
      );
    }

    Map<String, dynamic> currentUserResult;
    try {
      currentUserResult = await _authService.getCurrentUser();
    } catch (_) {
      return ProductApiResult<List<ProductBranchOption>>(
        success: false,
        message: branchResult.message,
        errors: branchResult.errors,
        statusCode: branchResult.statusCode,
      );
    }

    final fallbackBranches = _extractBranches(currentUserResult['data']);
    if (fallbackBranches.isNotEmpty) {
      return ProductApiResult<List<ProductBranchOption>>(
        success: true,
        message: branchResult.success
            ? branchResult.message
            : currentUserResult['message']?.toString() ??
                  'Branches retrieved successfully.',
        data: fallbackBranches,
        statusCode: currentUserResult['statusCode'] as int? ?? 200,
      );
    }

    return ProductApiResult<List<ProductBranchOption>>(
      success: false,
      message: _resolveBranchErrorMessage(
        branchResult.message,
        currentUserResult['message']?.toString(),
      ),
      errors: branchResult.errors,
      statusCode: branchResult.statusCode,
    );
  }

  Future<ProductApiResult<List<ProductLookupOption>>> fetchCategories({
    String? branchReference,
  }) {
    return _fetchLookupCollection(
      url: ApiConstants.productCategories,
      branchReference: branchReference,
    );
  }

  Future<ProductApiResult<List<ProductLookupOption>>> fetchUnits({
    String? branchReference,
  }) {
    return _fetchLookupCollection(
      url: ApiConstants.productUnits,
      branchReference: branchReference,
    );
  }

  Future<ProductApiResult<List<ProductLookupOption>>> fetchBrands({
    String? branchReference,
  }) {
    return _fetchLookupCollection(
      url: ApiConstants.productBrands,
      branchReference: branchReference,
    );
  }

  Future<ProductApiResult<ProductLookupOption>> createCategory({
    String? branchReference,
    required String name,
    String? description,
  }) {
    final branchContext = _branchContextBody(branchReference: branchReference);
    if (branchContext == null) {
      return Future.value(_missingBranchContextResult<ProductLookupOption>());
    }

    return _createLookupItem(
      url: ApiConstants.productCategories,
      body: {
        ...branchContext,
        'name': name,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }

  Future<ProductApiResult<ProductLookupOption>> createBrand({
    String? branchReference,
    required String name,
    String? description,
  }) {
    final branchContext = _branchContextBody(branchReference: branchReference);
    if (branchContext == null) {
      return Future.value(_missingBranchContextResult<ProductLookupOption>());
    }

    return _createLookupItem(
      url: ApiConstants.productBrands,
      body: {
        ...branchContext,
        'name': name,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }

  Future<ProductApiResult<ProductLookupOption>> createUnit({
    String? branchReference,
    required String name,
    required String shortName,
    String? description,
  }) {
    final branchContext = _branchContextBody(branchReference: branchReference);
    if (branchContext == null) {
      return Future.value(_missingBranchContextResult<ProductLookupOption>());
    }

    return _createLookupItem(
      url: ApiConstants.productUnits,
      body: {
        ...branchContext,
        'name': name,
        'short_name': shortName,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }

  Future<ProductApiResult<Map<String, dynamic>>> createProduct({
    String? branchReference,
    required int categoryId,
    required int unitId,
    int? brandId,
    required String name,
    String? sku,
    String? barcode,
    String? description,
    String? imagePath,
    Uint8List? imageBytes,
    String? imageFileName,
    bool isActive = true,
  }) async {
    final branchContext = _branchContextBody(branchReference: branchReference);
    if (branchContext == null) {
      return _missingBranchContextResult<Map<String, dynamic>>();
    }

    final body = <String, dynamic>{
      ...branchContext,
      'category_id': categoryId,
      'unit_id': unitId,
      if (brandId != null) 'brand_id': brandId,
      'name': name,
      if (sku != null && sku.trim().isNotEmpty) 'sku': sku.trim(),
      if (barcode != null && barcode.trim().isNotEmpty)
        'barcode': barcode.trim(),
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (imagePath != null && imagePath.trim().isNotEmpty)
        'image_path': imagePath.trim(),
      'is_active': isActive,
    };

    final result = imageBytes == null || imageBytes.isEmpty
        ? await _sendAuthorizedRequest(
            method: 'POST',
            url: ApiConstants.products,
            body: body,
          )
        : await _sendAuthorizedMultipartRequest(
            method: 'POST',
            url: ApiConstants.products,
            fields: body.map(
              (key, value) => MapEntry(key, _formatMultipartFieldValue(value)),
            ),
            fileFieldName: 'image',
            fileBytes: imageBytes,
            fileName: _normalizeImageFileName(imageFileName),
          );

    final data = result.data is Map<String, dynamic>
        ? Map<String, dynamic>.from(result.data as Map<String, dynamic>)
        : null;

    return ProductApiResult<Map<String, dynamic>>(
      success: result.success,
      message: result.message,
      data: data,
      errors: result.errors,
      statusCode: result.statusCode,
    );
  }

  Future<ProductApiResult<List<ProductCatalogProduct>>> fetchProducts({
    String? branchReference,
    String? search,
    bool cacheBust = false,
  }) async {
    final branchContext = _branchContextQuery(branchReference: branchReference);
    if (branchContext == null) {
      return _missingBranchContextResult<List<ProductCatalogProduct>>();
    }

    final queryParameters = <String, String>{
      ...branchContext,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (cacheBust) '_t': DateTime.now().microsecondsSinceEpoch.toString(),
    };
    final uri = Uri.parse(
      ApiConstants.products,
    ).replace(queryParameters: queryParameters);
    final result = await _sendAuthorizedRequest(
      method: 'GET',
      url: uri.toString(),
    );
    final products = _extractProducts(result.data);

    return ProductApiResult<List<ProductCatalogProduct>>(
      success: result.success,
      message: result.message,
      data: result.success ? products : const <ProductCatalogProduct>[],
      errors: result.errors,
      statusCode: result.statusCode,
    );
  }

  Future<ProductApiResult<List<ProductLookupOption>>> _fetchLookupCollection({
    required String url,
    String? branchReference,
  }) async {
    final branchContext = _branchContextQuery(branchReference: branchReference);
    if (branchContext == null) {
      return _missingBranchContextResult<List<ProductLookupOption>>();
    }

    final uri = Uri.parse(url).replace(queryParameters: branchContext);
    final result = await _sendAuthorizedRequest(
      method: 'GET',
      url: uri.toString(),
    );
    final items = _extractLookupItems(result.data);

    return ProductApiResult<List<ProductLookupOption>>(
      success: result.success,
      message: result.message,
      data: result.success ? items : const <ProductLookupOption>[],
      errors: result.errors,
      statusCode: result.statusCode,
    );
  }

  Future<ProductApiResult<ProductLookupOption>> _createLookupItem({
    required String url,
    required Map<String, dynamic> body,
  }) async {
    final result = await _sendAuthorizedRequest(
      method: 'POST',
      url: url,
      body: body,
    );

    ProductLookupOption? item;
    if (result.data is Map<String, dynamic>) {
      try {
        item = ProductLookupOption.fromJson(
          Map<String, dynamic>.from(result.data as Map<String, dynamic>),
        );
      } on FormatException {
        item = null;
      }
    }

    return ProductApiResult<ProductLookupOption>(
      success: result.success,
      message: result.message,
      data: item,
      errors: result.errors,
      statusCode: result.statusCode,
    );
  }

  Map<String, String>? _branchContextQuery({String? branchReference}) {
    final normalizedReference = branchReference?.trim();
    if (normalizedReference != null && normalizedReference.isNotEmpty) {
      return {'branch_reference': normalizedReference};
    }

    return null;
  }

  Map<String, dynamic>? _branchContextBody({String? branchReference}) {
    final normalizedReference = branchReference?.trim();
    if (normalizedReference != null && normalizedReference.isNotEmpty) {
      return {'branch_reference': normalizedReference};
    }

    return null;
  }

  ProductApiResult<T> _missingBranchContextResult<T>() {
    return ProductApiResult<T>(
      success: false,
      message: 'A valid branch reference is required.',
      errors: const {
        'branch_reference': ['A valid branch reference is required.'],
      },
    );
  }

  Future<ProductApiResult<dynamic>> _sendAuthorizedRequest({
    required String method,
    required String url,
    Map<String, dynamic>? body,
  }) async {
    final token = await _authService.getToken();
    if (token == null || token.isEmpty) {
      return const ProductApiResult<dynamic>(
        success: false,
        message: 'Not authenticated.',
        statusCode: 401,
      );
    }

    try {
      final uri = Uri.parse(url);
      late http.Response response;
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
        'Cache-Control': 'no-cache',
        'Pragma': 'no-cache',
      };

      switch (method.toUpperCase()) {
        case 'GET':
          response = await http.get(uri, headers: headers);
          break;
        case 'POST':
          response = await http.post(
            uri,
            headers: headers,
            body: jsonEncode(body ?? const <String, dynamic>{}),
          );
          break;
        default:
          return ProductApiResult<dynamic>(
            success: false,
            message: 'Unsupported request method: $method.',
          );
      }

      return _handleResponse(response);
    } catch (_) {
      return const ProductApiResult<dynamic>(
        success: false,
        message: 'Request failed. Please try again.',
      );
    }
  }

  Future<ProductApiResult<dynamic>> _sendAuthorizedMultipartRequest({
    required String method,
    required String url,
    required Map<String, String> fields,
    required String fileFieldName,
    required Uint8List fileBytes,
    required String fileName,
  }) async {
    final token = await _authService.getToken();
    if (token == null || token.isEmpty) {
      return const ProductApiResult<dynamic>(
        success: false,
        message: 'Not authenticated.',
        statusCode: 401,
      );
    }

    try {
      final request = http.MultipartRequest(
        method.toUpperCase(),
        Uri.parse(url),
      );
      request.headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      });
      request.fields.addAll(fields);
      request.files.add(
        http.MultipartFile.fromBytes(
          fileFieldName,
          fileBytes,
          filename: fileName,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return _handleResponse(response);
    } catch (_) {
      return const ProductApiResult<dynamic>(
        success: false,
        message: 'Request failed. Please try again.',
      );
    }
  }

  String _normalizeImageFileName(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return 'product.jpg';
    }

    final sanitized = trimmed
        .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    if (RegExp(
      r'\.(jpg|jpeg|png|webp)$',
      caseSensitive: false,
    ).hasMatch(sanitized)) {
      return sanitized;
    }
    return '$sanitized.jpg';
  }

  String _formatMultipartFieldValue(dynamic value) {
    if (value is bool) {
      return value ? '1' : '0';
    }
    return value.toString();
  }

  ProductApiResult<dynamic> _handleResponse(http.Response response) {
    final rawBody = utf8.decode(response.bodyBytes).trim();

    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, dynamic>) {
        return ProductApiResult<dynamic>(
          success: false,
          message: rawBody.isEmpty
              ? 'Network error or invalid response.'
              : rawBody,
          statusCode: response.statusCode,
        );
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ProductApiResult<dynamic>(
          success: decoded['success'] == false ? false : true,
          message:
              _extractMessage(decoded) ?? 'Request completed successfully.',
          data: decoded['data'],
          errors: _normalizeErrors(decoded['errors']),
          statusCode: response.statusCode,
        );
      }

      return ProductApiResult<dynamic>(
        success: false,
        message:
            _extractPrimaryErrorMessage(decoded) ??
            _extractMessage(decoded) ??
            'Request failed with status ${response.statusCode}.',
        data: decoded['data'],
        errors: _normalizeErrors(decoded['errors']),
        statusCode: response.statusCode,
      );
    } catch (_) {
      return ProductApiResult<dynamic>(
        success: false,
        message: rawBody.isEmpty
            ? 'Network error or invalid response.'
            : rawBody,
        statusCode: response.statusCode,
      );
    }
  }

  String? _extractMessage(Map<String, dynamic> json) {
    final directMessage = json['message']?.toString().trim();
    if (directMessage != null && directMessage.isNotEmpty) {
      return directMessage;
    }

    final errors = _normalizeErrors(json['errors']);
    for (final fieldErrors in errors.values) {
      if (fieldErrors.isNotEmpty) {
        return fieldErrors.first;
      }
    }

    return null;
  }

  String? _extractPrimaryErrorMessage(Map<String, dynamic> json) {
    final errors = _normalizeErrors(json['errors']);
    for (final fieldErrors in errors.values) {
      if (fieldErrors.isNotEmpty) {
        return fieldErrors.first;
      }
    }
    return null;
  }

  Map<String, List<String>> _normalizeErrors(dynamic errors) {
    if (errors is! Map) {
      return const <String, List<String>>{};
    }

    final normalized = <String, List<String>>{};
    errors.forEach((key, value) {
      final errorKey = key.toString();
      if (value is List) {
        normalized[errorKey] = value
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty)
            .toList();
        return;
      }

      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) {
        normalized[errorKey] = <String>[text];
      }
    });

    return normalized;
  }

  List<ProductBranchOption> _extractBranches(dynamic data) {
    final candidates = <ProductBranchOption>[];

    void addBranch(dynamic value, {String? businessName}) {
      final map = _normalizeMap(value);
      if (map == null) return;
      try {
        final branch = ProductBranchOption.fromJson({
          ...map,
          if (businessName != null &&
              (map['business_name'] == null || map['business'] == null))
            'business_name': businessName,
        });
        candidates.add(branch);
      } on FormatException {
        // Ignore unrelated records.
      }
    }

    void addBranchList(dynamic value, {String? businessName}) {
      if (value is! List) return;
      for (final item in value) {
        addBranch(item, businessName: businessName);
      }
    }

    addBranchList(data);
    addBranch(data);

    final dataMap = _normalizeMap(data);
    if (dataMap != null) {
      addBranch(dataMap['branch']);
      addBranchList(dataMap['branches']);
      addBranchList(dataMap['branches_data']);

      final nestedData = dataMap['data'];
      addBranchList(nestedData);
      addBranch(nestedData);
      final nestedMap = _normalizeMap(nestedData);
      if (nestedMap != null) {
        addBranch(nestedMap['branch']);
        addBranchList(nestedMap['branches']);
        addBranchList(nestedMap['branches_data']);
      }

      final user = _normalizeMap(dataMap['user']);
      if (user != null) {
        addBranch(user['branch']);
        addBranchList(user['branches']);
      }

      final branchSession = _normalizeMap(dataMap['branch_session']);
      if (branchSession != null) {
        addBranch(branchSession['branch']);
        addBranchList(branchSession['branches']);
      }

      final businesses = dataMap['businesses'];
      if (businesses is List) {
        for (final item in businesses) {
          final businessMap = _normalizeMap(item);
          if (businessMap == null) continue;
          addBranchList(
            businessMap['branches'],
            businessName:
                businessMap['business_name']?.toString() ??
                businessMap['name']?.toString(),
          );
        }
      }
    }

    final unique = <int, ProductBranchOption>{};
    for (final branch in candidates) {
      unique[branch.id] = branch;
    }

    final branches = unique.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return branches;
  }

  List<ProductLookupOption> _extractLookupItems(dynamic data) {
    final values = data is List
        ? data
        : _normalizeMap(data)?['data'] is List
        ? _normalizeMap(data)!['data'] as List
        : const <dynamic>[];

    final items = <ProductLookupOption>[];
    for (final item in values) {
      final map = _normalizeMap(item);
      if (map == null) continue;
      try {
        items.add(ProductLookupOption.fromJson(map));
      } on FormatException {
        // Ignore malformed items.
      }
    }

    items.sort(
      (a, b) =>
          a.displayLabel.toLowerCase().compareTo(b.displayLabel.toLowerCase()),
    );
    return items;
  }

  List<ProductCatalogProduct> _extractProducts(dynamic data) {
    final values = <dynamic>[];

    void addList(dynamic value) {
      if (value is List) {
        values.addAll(value);
      }
    }

    addList(data);

    final dataMap = _normalizeMap(data);
    if (dataMap != null) {
      addList(dataMap['products']);
      addList(dataMap['items']);
      addList(dataMap['records']);

      final nestedData = dataMap['data'];
      addList(nestedData);

      final nestedMap = _normalizeMap(nestedData);
      if (nestedMap != null) {
        addList(nestedMap['products']);
        addList(nestedMap['items']);
        addList(nestedMap['records']);
        addList(nestedMap['data']);
      }
    }

    final products = <ProductCatalogProduct>[];
    for (final item in values) {
      final map = _normalizeMap(item);
      if (map == null) continue;
      try {
        products.add(ProductCatalogProduct.fromJson(map));
      } on FormatException {
        // Ignore malformed product records.
      }
    }

    products.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return products;
  }

  Map<String, dynamic>? _normalizeMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    return null;
  }

  String _resolveBranchErrorMessage(
    String primaryMessage,
    String? secondaryMessage,
  ) {
    final primary = primaryMessage.trim();
    if (primary.isNotEmpty &&
        primary.toLowerCase() != 'request completed successfully.') {
      return primary;
    }

    final secondary = secondaryMessage?.trim();
    if (secondary != null && secondary.isNotEmpty) {
      return secondary;
    }

    return 'No branches were available for this account.';
  }
}
