import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../models/nearby_place.dart';

class PlacesService {
  final http.Client _httpClient;

  PlacesService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  Future<List<NearbyPlace>> fetchNearbyPlaces(
    double latitude,
    double longitude, {
    int radiusMeters = 2500,
    int limit = 30,
  }) async {
    final query = '''
[out:json][timeout:12];
(
  node(around:$radiusMeters,$latitude,$longitude)["amenity"~"place_of_worship|hospital|clinic|pharmacy|restaurant|cafe|marketplace"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["amenity"~"place_of_worship|hospital|clinic|pharmacy|restaurant|cafe|marketplace"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["tourism"~"hotel|guest_house|resort|attraction|museum|viewpoint|monument"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["tourism"~"hotel|guest_house|resort|attraction|museum|viewpoint|monument"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["shop"~"supermarket|mall|department_store|convenience"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["shop"~"supermarket|mall|department_store|convenience"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["historic"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["leisure"="park"]["name"];
);
out center 60;
''';

    final response = await _httpClient.post(
      Uri.parse('https://overpass-api.de/api/interpreter'),
      headers: const {
        'Content-Type': 'application/x-www-form-urlencoded',
        'User-Agent': 'WhereAmI-FlutterApp/1.0',
      },
      body: {'data': query},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to fetch nearby places (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final elements = decoded['elements'] as List<dynamic>? ?? const [];

    final seenNames = <String>{};
    final places = <NearbyPlace>[];

    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final tags = raw['tags'] as Map<String, dynamic>? ?? const {};
      final name = (tags['name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;

      final normalizedName = name.toLowerCase();
      if (!seenNames.add(normalizedName)) continue;

      final center = raw['center'] as Map<String, dynamic>?;
      final lat = (raw['lat'] as num?)?.toDouble() ??
          (center?['lat'] as num?)?.toDouble();
      final lon = (raw['lon'] as num?)?.toDouble() ??
          (center?['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) continue;

      final category = _categorize(tags);
      final distance = _haversineMeters(latitude, longitude, lat, lon);
      final subtitle = _buildSubtitle(tags, category);

      places.add(
        NearbyPlace(
          id: '${raw['type'] ?? 'node'}_${raw['id'] ?? name.hashCode}',
          name: name,
          category: category,
          distanceMeters: distance,
          latitude: lat,
          longitude: lon,
          subtitle: subtitle,
        ),
      );
    }

    places.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    if (places.length > limit) {
      return places.sublist(0, limit);
    }
    return places;
  }

  PlaceCategory _categorize(Map<String, dynamic> tags) {
    final amenity = tags['amenity'] as String?;
    final tourism = tags['tourism'] as String?;
    final shop = tags['shop'] as String?;
    final historic = tags['historic'] as String?;
    final leisure = tags['leisure'] as String?;

    if (amenity == 'place_of_worship') return PlaceCategory.temple;
    if (amenity == 'hospital' ||
        amenity == 'clinic' ||
        amenity == 'pharmacy') {
      return PlaceCategory.hospital;
    }
    if (tourism == 'hotel' ||
        tourism == 'guest_house' ||
        tourism == 'resort') {
      return PlaceCategory.hotel;
    }
    if (tourism != null || historic != null || leisure == 'park') {
      return PlaceCategory.tourist;
    }
    if (shop != null || amenity == 'marketplace') {
      return PlaceCategory.shop;
    }
    if (amenity == 'restaurant' || amenity == 'cafe') {
      return PlaceCategory.restaurant;
    }
    return PlaceCategory.other;
  }

  String _buildSubtitle(Map<String, dynamic> tags, PlaceCategory category) {
    final street = tags['addr:street'] as String?;
    if (street != null && street.trim().isNotEmpty) {
      return street.trim();
    }
    final religion = tags['religion'] as String?;
    if (category == PlaceCategory.temple &&
        religion != null &&
        religion.trim().isNotEmpty) {
      final r = religion.trim();
      return '${r[0].toUpperCase()}${r.substring(1)} place of worship';
    }
    return category.label;
  }

  double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  double _toRadians(double deg) => deg * (math.pi / 180.0);
}
