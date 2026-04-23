class ProductBranchOption {
  const ProductBranchOption({
    required this.id,
    required this.name,
    this.branchReference,
    this.businessName,
  });

  final int id;
  final String name;
  final String? branchReference;
  final String? businessName;

  String get displayLabel {
    final business = businessName?.trim();
    if (business == null || business.isEmpty) {
      return name;
    }
    return '$name - $business';
  }

  factory ProductBranchOption.fromJson(Map<String, dynamic> json) {
    final id = _parseRequiredInt(
      json['id'] ?? json['branch_id'],
      fieldName: 'branch id',
    );
    return ProductBranchOption(
      id: id,
      name: _pickString(json, const ['branch_name', 'name']) ?? 'Branch $id',
      branchReference: _pickString(json, const [
        'branch_reference',
        'branchReference',
      ]),
      businessName: _pickString(json, const [
        'business_name',
        'company_name',
        'business',
        'company',
      ]),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'branch_id': id,
      if (branchReference != null && branchReference!.trim().isNotEmpty)
        'branch_reference': branchReference,
      'branch_name': name,
      if (businessName != null && businessName!.trim().isNotEmpty)
        'business_name': businessName,
    };
  }
}

class ProductLookupOption {
  const ProductLookupOption({
    required this.id,
    required this.name,
    this.branchId,
    this.branchReference,
    this.shortName,
    this.slug,
    this.description,
    this.isActive = true,
  });

  final int id;
  final int? branchId;
  final String? branchReference;
  final String name;
  final String? shortName;
  final String? slug;
  final String? description;
  final bool isActive;

  String get displayLabel {
    final short = shortName?.trim();
    if (short == null || short.isEmpty) {
      return name;
    }
    return '$name ($short)';
  }

  factory ProductLookupOption.fromJson(Map<String, dynamic> json) {
    return ProductLookupOption(
      id: _parseRequiredInt(json['id'], fieldName: 'lookup id'),
      branchId: _parseInt(json['branch_id']),
      branchReference: _pickString(json, const [
        'branch_reference',
        'branchReference',
      ]),
      name: _pickString(json, const ['name']) ?? 'Unnamed option',
      shortName: _pickString(json, const ['short_name']),
      slug: _pickString(json, const ['slug']),
      description: _pickString(json, const ['description']),
      isActive: _parseBool(json['is_active']) ?? true,
    );
  }
}

class ProductCatalogProduct {
  const ProductCatalogProduct({
    required this.id,
    required this.name,
    this.branchReference,
    this.sku,
    this.barcode,
    this.categoryName,
    this.brandName,
    this.unitName,
    this.description,
    this.imageUrl,
    this.imagePath,
    this.isActive = true,
  });

  final int id;
  final String name;
  final String? branchReference;
  final String? sku;
  final String? barcode;
  final String? categoryName;
  final String? brandName;
  final String? unitName;
  final String? description;
  final String? imageUrl;
  final String? imagePath;
  final bool isActive;

  factory ProductCatalogProduct.fromJson(Map<String, dynamic> json) {
    final id = _parseRequiredInt(json['id'], fieldName: 'product id');
    return ProductCatalogProduct(
      id: id,
      name:
          _pickString(json, const ['name', 'product_name', 'productName']) ??
          'Product $id',
      branchReference: _pickString(json, const [
        'branch_reference',
        'branchReference',
      ]),
      sku: _pickString(json, const ['sku', 'product_code', 'productCode']),
      barcode: _pickString(json, const ['barcode', 'bar_code', 'barCode']),
      categoryName:
          _pickString(json, const ['category_name', 'categoryName']) ??
          _pickRelationName(json['category'], const ['name']),
      brandName:
          _pickString(json, const ['brand_name', 'brandName']) ??
          _pickRelationName(json['brand'], const ['name']),
      unitName:
          _pickString(json, const ['unit_name', 'unitName']) ??
          _pickRelationName(json['unit'], const ['name', 'short_name']),
      description: _pickString(json, const ['description']),
      imageUrl: _pickString(json, const [
        'image_url',
        'imageUrl',
        'photo_url',
        'photoUrl',
      ]),
      imagePath: _pickString(json, const [
        'image_path',
        'imagePath',
        'picture',
      ]),
      isActive: _parseBool(json['is_active']) ?? true,
    );
  }
}

class ProductApiResult<T> {
  const ProductApiResult({
    required this.success,
    required this.message,
    this.data,
    this.errors = const <String, List<String>>{},
    this.statusCode = 0,
  });

  final bool success;
  final String message;
  final T? data;
  final Map<String, List<String>> errors;
  final int statusCode;
}

int _parseRequiredInt(dynamic value, {required String fieldName}) {
  final parsed = _parseInt(value);
  if (parsed == null) {
    throw FormatException('Missing or invalid $fieldName.');
  }
  return parsed;
}

int? _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.toInt();
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

bool? _parseBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
  }
  return null;
}

String? _pickString(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value == null) continue;
    final text = value.toString().trim();
    if (text.isNotEmpty) return text;
  }
  return null;
}

String? _pickRelationName(dynamic value, List<String> keys) {
  if (value is String) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  final map = _normalizeMap(value);
  if (map == null) return null;
  return _pickString(map, keys);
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
