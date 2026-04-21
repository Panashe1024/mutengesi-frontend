class ProductBranchOption {
  const ProductBranchOption({
    required this.id,
    required this.name,
    this.businessName,
  });

  final int id;
  final String name;
  final String? businessName;

  String get displayLabel {
    final business = businessName?.trim();
    if (business == null || business.isEmpty) {
      return name;
    }
    return '$name - $business';
  }

  factory ProductBranchOption.fromJson(Map<String, dynamic> json) {
    return ProductBranchOption(
      id: _parseRequiredInt(json['id'], fieldName: 'branch id'),
      name:
          _pickString(json, const ['branch_name', 'name']) ??
          'Branch ${json['id']}',
      businessName: _pickString(json, const [
        'business_name',
        'company_name',
        'business',
        'company',
      ]),
    );
  }
}

class ProductLookupOption {
  const ProductLookupOption({
    required this.id,
    required this.branchId,
    required this.name,
    this.shortName,
    this.slug,
    this.description,
    this.isActive = true,
  });

  final int id;
  final int branchId;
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
      branchId: _parseRequiredInt(
        json['branch_id'],
        fieldName: 'lookup branch_id',
      ),
      name: _pickString(json, const ['name']) ?? 'Unnamed option',
      shortName: _pickString(json, const ['short_name']),
      slug: _pickString(json, const ['slug']),
      description: _pickString(json, const ['description']),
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
