class CountryCitiesResponse {
  const CountryCitiesResponse({
    required this.error,
    required this.message,
    required this.cities,
  });

  final bool error;
  final String message;
  final List<String> cities;

  factory CountryCitiesResponse.fromJson(Map<String, dynamic> json) {
    final rawCities = json['data'];
    final cities = rawCities is List
        ? rawCities
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty)
            .toSet()
            .toList()
        : <String>[];

    cities.sort();

    return CountryCitiesResponse(
      error: json['error'] == true,
      message: (json['msg'] ?? '').toString(),
      cities: cities,
    );
  }
}
