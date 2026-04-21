import 'dart:convert';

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
    required int branchId,
  }) {
    return _fetchLookupCollection(
      url: ApiConstants.productCategories,
      branchId: branchId,
    );
  }

  Future<ProductApiResult<List<ProductLookupOption>>> fetchUnits({
    required int branchId,
  }) {
    return _fetchLookupCollection(
      url: ApiConstants.productUnits,
      branchId: branchId,
    );
  }

  Future<ProductApiResult<List<ProductLookupOption>>> fetchBrands({
    required int branchId,
  }) {
    return _fetchLookupCollection(
      url: ApiConstants.productBrands,
      branchId: branchId,
    );
  }

  Future<ProductApiResult<ProductLookupOption>> createCategory({
    required int branchId,
    required String name,
    String? description,
  }) {
    return _createLookupItem(
      url: ApiConstants.productCategories,
      body: {
        'branch_id': branchId,
        'name': name,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }

  Future<ProductApiResult<ProductLookupOption>> createBrand({
    required int branchId,
    required String name,
    String? description,
  }) {
    return _createLookupItem(
      url: ApiConstants.productBrands,
      body: {
        'branch_id': branchId,
        'name': name,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }

  Future<ProductApiResult<ProductLookupOption>> createUnit({
    required int branchId,
    required String name,
    required String shortName,
    String? description,
  }) {
    return _createLookupItem(
      url: ApiConstants.productUnits,
      body: {
        'branch_id': branchId,
        'name': name,
        'short_name': shortName,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
  }

  Future<ProductApiResult<Map<String, dynamic>>> createProduct({
    required int branchId,
    required int categoryId,
    required int unitId,
    int? brandId,
    required String name,
    String? sku,
    String? barcode,
    String? description,
    String? imagePath,
    bool isActive = true,
  }) async {
    final result = await _sendAuthorizedRequest(
      method: 'POST',
      url: ApiConstants.products,
      body: {
        'branch_id': branchId,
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
      },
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

  Future<ProductApiResult<List<ProductLookupOption>>> _fetchLookupCollection({
    required String url,
    required int branchId,
  }) async {
    final uri = Uri.parse(
      url,
    ).replace(queryParameters: {'branch_id': branchId.toString()});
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

    void addBranchList(dynamic value, {String? businessName}) {
      if (value is! List) return;
      for (final item in value) {
        final map = _normalizeMap(item);
        if (map == null) continue;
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
    }

    addBranchList(data);

    final dataMap = _normalizeMap(data);
    if (dataMap != null) {
      addBranchList(dataMap['branches']);
      addBranchList(dataMap['branches_data']);

      final nestedData = dataMap['data'];
      addBranchList(nestedData);
      final nestedMap = _normalizeMap(nestedData);
      if (nestedMap != null) {
        addBranchList(nestedMap['branches']);
        addBranchList(nestedMap['branches_data']);
      }

      final user = _normalizeMap(dataMap['user']);
      if (user != null) {
        addBranchList(user['branches']);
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
