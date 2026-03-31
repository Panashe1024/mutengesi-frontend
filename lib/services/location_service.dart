import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';
import '../models/country_cities_response.dart';

class LocationService {
  const LocationService();

  Future<List<String>> fetchCitiesByCountry(String country) async {
    final normalizedCountry = country.trim();
    if (normalizedCountry.isEmpty) {
      throw const LocationServiceException('Please select a country first.');
    }

    final postResponse = await http
        .post(
          Uri.parse(ApiConstants.countryCities),
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'country': normalizedCountry}),
        )
        .timeout(const Duration(seconds: 15));

    if (postResponse.statusCode >= 200 && postResponse.statusCode < 300) {
      return _parseCitiesResponse(
        response: postResponse,
        country: normalizedCountry,
      );
    }

    if (postResponse.statusCode == 301 ||
        postResponse.statusCode == 302 ||
        postResponse.statusCode == 307 ||
        postResponse.statusCode == 308) {
      final fallbackResponse = await http
          .get(
            Uri.parse(
              '${ApiConstants.countryCitiesQuery}?country=${Uri.encodeQueryComponent(normalizedCountry)}',
            ),
            headers: const {
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (fallbackResponse.statusCode >= 200 &&
          fallbackResponse.statusCode < 300) {
        return _parseCitiesResponse(
          response: fallbackResponse,
          country: normalizedCountry,
        );
      }

      throw LocationServiceException(
        'Failed to load cities. Server returned ${fallbackResponse.statusCode}.',
      );
    }

    throw LocationServiceException(
      'Failed to load cities. Server returned ${postResponse.statusCode}.',
    );
  }

  List<String> _parseCitiesResponse({
    required http.Response response,
    required String country,
  }) {
    final decodedBody = utf8.decode(response.bodyBytes);
    final json = jsonDecode(decodedBody);

    if (json is! Map<String, dynamic>) {
      throw const LocationServiceException(
        'Unexpected response format while loading cities.',
      );
    }

    final result = CountryCitiesResponse.fromJson(json);

    if (result.error) {
      throw LocationServiceException(
        result.message.isNotEmpty
            ? result.message
            : 'The city service returned an error.',
      );
    }

    if (result.cities.isEmpty) {
      throw LocationServiceException(
        result.message.isNotEmpty
            ? result.message
            : 'No cities were found for $country.',
      );
    }

    return result.cities;
  }
}

class LocationServiceException implements Exception {
  const LocationServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}
