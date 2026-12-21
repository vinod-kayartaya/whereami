import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../models/nearby_place.dart';

class PlacesService {
  final http.Client _httpClient;
  final String googleMapsApiKey;

  static const List<String> _overpassMirrors = [
    'https://overpass-api.de/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];

  PlacesService({
    http.Client? httpClient,
    String? googleMapsApiKey,
  })  : _httpClient = httpClient ?? http.Client(),
        googleMapsApiKey = googleMapsApiKey ??
            const String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  Future<List<NearbyPlace>> fetchNearbyPlaces(
    double latitude,
    double longitude, {
    int radiusMeters = 2500,
    int limit = 30,
    bool useGoogleApis = false,
  }) async {
    // 0. Use Google Places API (New) only for subscribed users
    if (useGoogleApis && googleMapsApiKey.isNotEmpty) {
      try {
        final googlePlaces = await _fetchFromGooglePlaces(
          latitude,
          longitude,
          radiusMeters: radiusMeters,
          limit: limit,
        );
        if (googlePlaces.isNotEmpty) {
          return googlePlaces;
        }
      } catch (_) {
        // Fall through to Overpass / Nominatim / Wikipedia
      }
    }

    // 1. Try Overpass mirrors (fastest valid response wins)
    try {
      final overpassPlaces = await _fetchFromOverpassMirrors(
        latitude,
        longitude,
        radiusMeters: radiusMeters,
        limit: limit,
      );
      if (overpassPlaces.isNotEmpty) {
        return overpassPlaces;
      }
    } catch (_) {
      // Fall through to Nominatim + Wikipedia fallback
    }

    // 2. Fallback: Nominatim bounded search + Wikipedia GeoSearch
    final fallbackPlaces = await _fetchFromNominatimAndWikipedia(
      latitude,
      longitude,
      limit: limit,
    );
    if (fallbackPlaces.isNotEmpty) {
      return fallbackPlaces;
    }

    throw Exception('Unable to load nearby places from any provider');
  }

  Future<List<NearbyPlace>> _fetchFromOverpassMirrors(
    double latitude,
    double longitude, {
    required int radiusMeters,
    required int limit,
  }) async {
    final query = '''
[out:json][timeout:12];
(
  node(around:$radiusMeters,$latitude,$longitude)["amenity"~"place_of_worship|hospital|clinic|doctors|pharmacy|restaurant|cafe|marketplace"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["amenity"~"place_of_worship|hospital|clinic|doctors|pharmacy|restaurant|cafe|marketplace"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["building"="temple"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["building"="temple"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["healthcare"~"pharmacy|clinic|hospital"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["healthcare"~"pharmacy|clinic|hospital"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["tourism"~"hotel|guest_house|resort|attraction|museum|viewpoint|monument"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["tourism"~"hotel|guest_house|resort|attraction|museum|viewpoint|monument"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["shop"~"chemist|medical_supply|supermarket|mall|department_store|convenience"]["name"];
  way(around:$radiusMeters,$latitude,$longitude)["shop"~"chemist|medical_supply|supermarket|mall|department_store|convenience"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["historic"]["name"];
  node(around:$radiusMeters,$latitude,$longitude)["leisure"="park"]["name"];
);
out center 60;
''';

    final completer = Completer<List<NearbyPlace>>();
    var remaining = _overpassMirrors.length;

    for (final mirror in _overpassMirrors) {
      _queryOverpassMirror(mirror, query, latitude, longitude, limit).then(
        (places) {
          if (!completer.isCompleted && places.isNotEmpty) {
            completer.complete(places);
          } else {
            remaining--;
            if (remaining == 0 && !completer.isCompleted) {
              completer.complete(const []);
            }
          }
        },
        onError: (_) {
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(const []);
          }
        },
      );
    }

    return completer.future;
  }

  Future<List<NearbyPlace>> _queryOverpassMirror(
    String url,
    String query,
    double latitude,
    double longitude,
    int limit,
  ) async {
    final response = await _httpClient.post(
      Uri.parse(url),
      headers: const {
        'Content-Type': 'application/x-www-form-urlencoded',
        'User-Agent': 'WhereAmI-FlutterApp/1.0',
      },
      body: {'data': query},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Overpass $url returned ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid Overpass JSON');
    }
    final elements = decoded['elements'];
    if (elements is! List) {
      throw Exception('Missing elements in Overpass response');
    }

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

  Future<List<NearbyPlace>> _fetchFromNominatimAndWikipedia(
    double latitude,
    double longitude, {
    required int limit,
  }) async {
    final seenNames = <String>{};
    final places = <NearbyPlace>[];

    const queries = <(String, PlaceCategory)>[
      ('temple', PlaceCategory.temple),
      ('pharmacy', PlaceCategory.medical),
      ('medical shop', PlaceCategory.medical),
      ('hospital', PlaceCategory.hospital),
      ('hotel', PlaceCategory.hotel),
      ('supermarket', PlaceCategory.shop),
      ('restaurant', PlaceCategory.restaurant),
    ];

    final delta = 0.03; // ~3.3 km
    final viewbox =
        '${(longitude - delta).toStringAsFixed(4)},${(latitude + delta).toStringAsFixed(4)},${(longitude + delta).toStringAsFixed(4)},${(latitude - delta).toStringAsFixed(4)}';

    final futures = <Future<List<NearbyPlace>>>[
      for (final (q, cat) in queries)
        _queryNominatimCategory(q, cat, viewbox, latitude, longitude),
      _queryWikipediaGeoSearch(latitude, longitude),
    ];

    final results = await Future.wait(futures);
    for (final list in results) {
      for (final place in list) {
        if (seenNames.add(place.name.toLowerCase())) {
          places.add(place);
        }
      }
    }

    places.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    if (places.length > limit) {
      return places.sublist(0, limit);
    }
    return places;
  }

  Future<List<NearbyPlace>> _queryNominatimCategory(
    String query,
    PlaceCategory category,
    String viewbox,
    double originLat,
    double originLon,
  ) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'q': query,
        'viewbox': viewbox,
        'bounded': '1',
        'limit': '6',
      });
      final response = await _httpClient.get(
        uri,
        headers: const {
          'User-Agent': 'WhereAmI-FlutterApp/1.0',
          'Accept-Language': 'en',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return const [];

      final results = <NearbyPlace>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final name = (item['name'] as String?)?.trim() ??
            (item['display_name'] as String?)?.split(',').first.trim();
        if (name == null || name.isEmpty) continue;
        final lat = double.tryParse(item['lat']?.toString() ?? '');
        final lon = double.tryParse(item['lon']?.toString() ?? '');
        if (lat == null || lon == null) continue;

        results.add(
          NearbyPlace(
            id: 'nom_${item['place_id'] ?? name.hashCode}',
            name: name,
            category: category,
            distanceMeters: _haversineMeters(originLat, originLon, lat, lon),
            latitude: lat,
            longitude: lon,
            subtitle: category.label,
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  Future<List<NearbyPlace>> _queryWikipediaGeoSearch(
    double latitude,
    double longitude,
  ) async {
    try {
      final uri = Uri.https('en.wikipedia.org', '/w/api.php', {
        'action': 'query',
        'list': 'geosearch',
        'gscoord': '$latitude|$longitude',
        'gsradius': '5000',
        'gslimit': '10',
        'format': 'json',
      });
      final response = await _httpClient.get(
        uri,
        headers: const {'User-Agent': 'WhereAmI-FlutterApp/1.0'},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return const [];
      final query = decoded['query'] as Map<String, dynamic>?;
      final geosearch = query?['geosearch'] as List<dynamic>? ?? const [];

      final results = <NearbyPlace>[];
      for (final item in geosearch) {
        if (item is! Map<String, dynamic>) continue;
        final title = (item['title'] as String?)?.trim();
        final lat = (item['lat'] as num?)?.toDouble();
        final lon = (item['lon'] as num?)?.toDouble();
        if (title == null || title.isEmpty || lat == null || lon == null) {
          continue;
        }
        final dist = (item['dist'] as num?)?.toDouble() ??
            _haversineMeters(latitude, longitude, lat, lon);

        results.add(
          NearbyPlace(
            id: 'wiki_${item['pageid'] ?? title.hashCode}',
            name: title,
            category: PlaceCategory.tourist,
            distanceMeters: dist,
            latitude: lat,
            longitude: lon,
            subtitle: 'Landmark / Point of Interest',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  PlaceCategory _categorize(Map<String, dynamic> tags) {
    final amenity = tags['amenity'] as String?;
    final tourism = tags['tourism'] as String?;
    final shop = tags['shop'] as String?;
    final healthcare = tags['healthcare'] as String?;
    final building = tags['building'] as String?;
    final historic = tags['historic'] as String?;
    final leisure = tags['leisure'] as String?;

    if (amenity == 'place_of_worship' || building == 'temple') {
      return PlaceCategory.temple;
    }
    if (amenity == 'pharmacy' ||
        shop == 'chemist' ||
        shop == 'medical_supply' ||
        healthcare == 'pharmacy') {
      return PlaceCategory.medical;
    }
    if (amenity == 'hospital' ||
        amenity == 'clinic' ||
        amenity == 'doctors' ||
        healthcare == 'hospital' ||
        healthcare == 'clinic') {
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

  Future<List<NearbyPlace>> _fetchFromGooglePlaces(
    double latitude,
    double longitude, {
    required int radiusMeters,
    required int limit,
  }) async {
    final response = await _httpClient
        .post(
          Uri.parse('https://places.googleapis.com/v1/places:searchNearby'),
          headers: {
            'Content-Type': 'application/json',
            'X-Goog-Api-Key': googleMapsApiKey,
            'X-Goog-FieldMask':
                'places.id,places.displayName,places.primaryType,places.types,places.shortFormattedAddress,places.location',
          },
          body: jsonEncode({
            'includedTypes': [
              'hindu_temple',
              'place_of_worship',
              'church',
              'mosque',
              'pharmacy',
              'drugstore',
              'hospital',
              'doctor',
              'hotel',
              'lodging',
              'resort_hotel',
              'tourist_attraction',
              'park',
              'museum',
              'historical_landmark',
              'shopping_mall',
              'supermarket',
              'department_store',
              'convenience_store',
              'restaurant',
              'cafe',
            ],
            'maxResultCount': limit.clamp(1, 20),
            'rankPreference': 'DISTANCE',
            'locationRestriction': {
              'circle': {
                'center': {'latitude': latitude, 'longitude': longitude},
                'radius': radiusMeters.toDouble(),
              },
            },
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Google Places API returned ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final rawPlaces = decoded['places'] as List<dynamic>? ?? const [];

    final seenNames = <String>{};
    final places = <NearbyPlace>[];

    for (final raw in rawPlaces) {
      if (raw is! Map<String, dynamic>) continue;
      final displayName = raw['displayName'] as Map<String, dynamic>?;
      final name = (displayName?['text'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;
      if (!seenNames.add(name.toLowerCase())) continue;

      final loc = raw['location'] as Map<String, dynamic>?;
      final lat = (loc?['latitude'] as num?)?.toDouble();
      final lon = (loc?['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) continue;

      final primaryType = (raw['primaryType'] as String?) ?? '';
      final types = (raw['types'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toSet();
      final category = _categorizeGooglePlace(primaryType, types);
      final distance = _haversineMeters(latitude, longitude, lat, lon);
      final shortAddress =
          (raw['shortFormattedAddress'] as String?)?.trim();

      places.add(
        NearbyPlace(
          id: 'g_${raw['id'] ?? name.hashCode}',
          name: name,
          category: category,
          distanceMeters: distance,
          latitude: lat,
          longitude: lon,
          subtitle: (shortAddress != null && shortAddress.isNotEmpty)
              ? shortAddress
              : category.label,
        ),
      );
    }

    places.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return places;
  }

  PlaceCategory _categorizeGooglePlace(
    String primaryType,
    Set<String> types,
  ) {
    if (primaryType == 'hindu_temple' ||
        primaryType == 'place_of_worship' ||
        primaryType == 'church' ||
        primaryType == 'mosque' ||
        types.contains('place_of_worship')) {
      return PlaceCategory.temple;
    }
    if (primaryType == 'pharmacy' ||
        primaryType == 'drugstore' ||
        types.contains('pharmacy')) {
      return PlaceCategory.medical;
    }
    if (primaryType == 'hospital' ||
        primaryType == 'doctor' ||
        types.contains('hospital')) {
      return PlaceCategory.hospital;
    }
    if (primaryType == 'hotel' ||
        primaryType == 'lodging' ||
        primaryType == 'resort_hotel' ||
        types.contains('lodging')) {
      return PlaceCategory.hotel;
    }
    if (primaryType == 'tourist_attraction' ||
        primaryType == 'park' ||
        primaryType == 'museum' ||
        primaryType == 'historical_landmark' ||
        types.contains('tourist_attraction')) {
      return PlaceCategory.tourist;
    }
    if (primaryType == 'shopping_mall' ||
        primaryType == 'supermarket' ||
        primaryType == 'department_store' ||
        primaryType == 'convenience_store' ||
        types.contains('shopping_mall')) {
      return PlaceCategory.shop;
    }
    if (primaryType == 'restaurant' ||
        primaryType == 'cafe' ||
        types.contains('restaurant')) {
      return PlaceCategory.restaurant;
    }
    return PlaceCategory.other;
  }

  double _toRadians(double deg) => deg * (math.pi / 180.0);
}
