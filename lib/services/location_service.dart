import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:geocoding/geocoding.dart' as native_geocoding;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationResult {
  final double latitude;
  final double longitude;
  final String localityName;
  final String fullAddress;
  final String? venueName;
  final String? venueType;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.localityName,
    required this.fullAddress,
    this.venueName,
    this.venueType,
  });
}

class LocationFailure implements Exception {
  final String message;
  final bool openSettingsSuggested;

  const LocationFailure(this.message, {this.openSettingsSuggested = false});

  @override
  String toString() => message;
}

class _VenueInfo {
  final String name;
  final String type;

  const _VenueInfo(this.name, this.type);
}

class LocationService {
  final http.Client _httpClient;
  final String googleMapsApiKey;

  static const List<String> _overpassMirrors = [
    'https://overpass-api.de/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  LocationService({
    http.Client? httpClient,
    String? googleMapsApiKey,
  })  : _httpClient = httpClient ?? http.Client(),
        googleMapsApiKey = googleMapsApiKey ??
            const String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  Future<LocationResult> detectCurrentLocation({
    bool useGoogleApis = false,
  }) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationFailure(
        'Location services (GPS) are turned off. Please enable GPS in your phone settings.',
        openSettingsSuggested: true,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const LocationFailure(
          'Location permission was denied. Please allow location access to find where you are.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        'Location permission is permanently denied. Please enable it from your app settings.',
        openSettingsSuggested: true,
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    return resolveLocality(
      position.latitude,
      position.longitude,
      useGoogleApis: useGoogleApis,
    );
  }

  Future<LocationResult> resolveLocality(
    double latitude,
    double longitude, {
    bool useGoogleApis = false,
  }) async {
    // 0. Use Google Geocoding + Places (New) only for subscribed users
    if (useGoogleApis && googleMapsApiKey.isNotEmpty) {
      try {
        final googleResult = await _resolveWithGoogleMaps(latitude, longitude);
        if (googleResult != null) {
          return googleResult;
        }
      } catch (_) {
        // Fall through to OpenStreetMap / native geocoder
      }
    }

    // Run fast Overpass is_in check, Nominatim zoom=18, and native geocoder in parallel
    final venueFuture = _detectContainingVenue(latitude, longitude);
    final nativeFuture = _resolveNativePlacemark(latitude, longitude);

    // Primary: OpenStreetMap Nominatim at zoom=18 for locality + building/campus/park
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': latitude.toStringAsFixed(6),
        'lon': longitude.toStringAsFixed(6),
        'zoom': '18',
        'addressdetails': '1',
      });

      final response = await _httpClient.get(
        uri,
        headers: const {
          'User-Agent': 'WhereAmI-FlutterApp/1.0',
          'Accept-Language': 'en',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final address = data['address'] as Map<String, dynamic>? ?? const {};

        final nominatimLocality = _pickClosestLocality(address) ??
            (data['name'] as String?)?.trim() ??
            '';
        final displayName = (data['display_name'] as String?)?.trim() ?? '';

        final nativePlace = await nativeFuture;
        final overpassVenue = await venueFuture;
        final nominatimVenue =
            _pickNominatimVenue(data, address, nominatimLocality);
        final venue = overpassVenue ?? nominatimVenue;

        final nativeSubLocality = _cleanSubLocality(nativePlace?.subLocality);
        final locality = nativeSubLocality ?? nominatimLocality;

        if (locality.isNotEmpty) {
          return LocationResult(
            latitude: latitude,
            longitude: longitude,
            localityName: locality,
            fullAddress: displayName.isNotEmpty ? displayName : locality,
            venueName: venue?.name,
            venueType: venue?.type,
          );
        }
      }
    } catch (_) {
      // Fall through to native geocoder
    }

    final fallbackVenue = await venueFuture;
    final place = await nativeFuture;

    // Secondary: Native platform geocoder (Android/iOS)
    if (place != null) {
      final candidates = [
        _cleanSubLocality(place.subLocality),
        place.locality,
        place.subAdministrativeArea,
        place.administrativeArea,
        place.name,
      ];
      final locality = candidates
          .whereType<String>()
          .map((e) => e.trim())
          .firstWhere((e) => e.isNotEmpty, orElse: () => 'Current Location');

      final parts = [
        place.subLocality,
        place.locality,
        place.administrativeArea,
        place.country,
      ]
          .whereType<String>()
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();

      return LocationResult(
        latitude: latitude,
        longitude: longitude,
        localityName: locality,
        fullAddress: parts.isNotEmpty ? parts.join(', ') : locality,
        venueName: fallbackVenue?.name,
        venueType: fallbackVenue?.type,
      );
    }

    final coords =
        '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';
    return LocationResult(
      latitude: latitude,
      longitude: longitude,
      localityName: 'Current Location',
      fullAddress: 'GPS Coordinates: $coords',
      venueName: fallbackVenue?.name,
      venueType: fallbackVenue?.type,
    );
  }

  Future<LocationResult?> _resolveWithGoogleMaps(
    double latitude,
    double longitude,
  ) async {
    final geocodeFuture = _queryGoogleGeocode(latitude, longitude);
    final venueFuture = _queryGoogleContainingVenue(latitude, longitude);

    final geocode = await geocodeFuture;
    final venue = await venueFuture;

    if (geocode == null) return null;

    return LocationResult(
      latitude: latitude,
      longitude: longitude,
      localityName: geocode.$1,
      fullAddress: geocode.$2,
      venueName: venue?.name ?? geocode.$3?.name,
      venueType: venue?.type ?? geocode.$3?.type,
    );
  }

  Future<(String, String, _VenueInfo?)?> _queryGoogleGeocode(
    double latitude,
    double longitude,
  ) async {
    final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
      'latlng': '$latitude,$longitude',
      'key': googleMapsApiKey,
    });

    final response =
        await _httpClient.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return null;

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['status'] != 'OK') return null;

    final results = data['results'] as List<dynamic>? ?? const [];
    if (results.isEmpty) return null;

    final first = results.first as Map<String, dynamic>;
    final formattedAddress =
        (first['formatted_address'] as String?)?.trim() ?? '';
    final components =
        (first['address_components'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

    const priorityTypes = [
      'sublocality_level_2',
      'sublocality_level_1',
      'sublocality',
      'neighborhood',
      'locality',
      'administrative_area_level_2',
      'administrative_area_level_1',
    ];

    String? locality;
    for (final targetType in priorityTypes) {
      for (final comp in components) {
        final types = (comp['types'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toSet();
        if (types.contains(targetType)) {
          final name = (comp['long_name'] as String?)?.trim();
          if (name != null &&
              name.isNotEmpty &&
              !name.contains('+') &&
              !RegExp(r'^\d+$').hasMatch(name)) {
            locality = name;
            break;
          }
        }
      }
      if (locality != null) break;
    }

    _VenueInfo? premiseVenue;
    for (final comp in components) {
      final types = (comp['types'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toSet();
      if (types.contains('premise') || types.contains('point_of_interest')) {
        final name = (comp['long_name'] as String?)?.trim();
        if (name != null &&
            name.isNotEmpty &&
            name != locality &&
            !name.contains('+')) {
          premiseVenue = _VenueInfo(name, 'Building');
          break;
        }
      }
    }

    final resolvedLocality = locality ?? 'Current Location';
    return (
      resolvedLocality,
      formattedAddress.isNotEmpty ? formattedAddress : resolvedLocality,
      premiseVenue,
    );
  }

  Future<_VenueInfo?> _queryGoogleContainingVenue(
    double latitude,
    double longitude,
  ) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('https://places.googleapis.com/v1/places:searchNearby'),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': googleMapsApiKey,
              'X-Goog-FieldMask':
                  'places.displayName,places.primaryType,places.types,places.location',
            },
            body: jsonEncode({
              'maxResultCount': 5,
              'rankPreference': 'DISTANCE',
              'locationRestriction': {
                'circle': {
                  'center': {'latitude': latitude, 'longitude': longitude},
                  'radius': 60.0,
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final places = data['places'] as List<dynamic>? ?? const [];
      if (places.isEmpty) return null;

      const ignoredPrimaryTypes = {
        'atm',
        'bus_stop',
        'bus_station',
        'transit_station',
        'taxi_stand',
        'parking',
        'gas_station',
        'electric_vehicle_charging_station',
        'public_bath',
        'public_bathroom',
      };

      const largeVenueTypes = {
        'shopping_mall',
        'park',
        'university',
        'hospital',
        'corporate_office',
        'apartment_building',
        'apartment_complex',
        'condominium_complex',
        'stadium',
        'airport',
        'train_station',
        'convention_center',
      };

      _VenueInfo? bestVenue;
      var bestPriority = -1;

      for (final raw in places) {
        if (raw is! Map<String, dynamic>) continue;
        final displayName = raw['displayName'] as Map<String, dynamic>?;
        final name = (displayName?['text'] as String?)?.trim();
        if (name == null || name.isEmpty) continue;

        final primaryType = (raw['primaryType'] as String?) ?? '';
        final types = (raw['types'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toSet();

        if (ignoredPrimaryTypes.contains(primaryType)) continue;

        final loc = raw['location'] as Map<String, dynamic>?;
        final pLat = (loc?['latitude'] as num?)?.toDouble();
        final pLon = (loc?['longitude'] as num?)?.toDouble();

        final isLargeVenue = largeVenueTypes.contains(primaryType) ||
            types.any(largeVenueTypes.contains);

        if (pLat != null && pLon != null) {
          final dist = _haversineMeters(latitude, longitude, pLat, pLon);
          final maxAllowed = isLargeVenue ? 60.0 : 35.0;
          if (dist > maxAllowed) continue;
        }

        final priority = isLargeVenue ? 2 : 1;
        if (priority > bestPriority) {
          bestPriority = priority;
          if (primaryType == 'shopping_mall' ||
              types.contains('shopping_mall')) {
            bestVenue = _VenueInfo(name, 'Mall');
          } else if (primaryType == 'park' || types.contains('park')) {
            bestVenue = _VenueInfo(name, 'Park');
          } else if (primaryType == 'corporate_office' ||
              types.contains('corporate_office') ||
              primaryType == 'university') {
            bestVenue = _VenueInfo(name, 'Office');
          } else {
            bestVenue = _VenueInfo(name, 'Building');
          }
          if (isLargeVenue) break;
        }
      }
      return bestVenue;
    } catch (_) {
      return null;
    }
  }

  double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371000.0;
    final dLat = (lat2 - lat1) * (math.pi / 180.0);
    final dLon = (lon2 - lon1) * (math.pi / 180.0);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * (math.pi / 180.0)) *
            math.cos(lat2 * (math.pi / 180.0)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  Future<native_geocoding.Placemark?> _resolveNativePlacemark(
    double latitude,
    double longitude,
  ) async {
    try {
      final placemarks = await native_geocoding.Geocoding()
          .placemarkFromCoordinates(latitude, longitude);
      return placemarks.isNotEmpty ? placemarks.first : null;
    } catch (_) {
      return null;
    }
  }

  String? _cleanSubLocality(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    // Ignore Google Plus Codes (e.g. "VXJW+62") or pure numbers
    if (trimmed.contains('+') || RegExp(r'^\d+$').hasMatch(trimmed)) {
      return null;
    }
    return trimmed;
  }

  Future<_VenueInfo?> _detectContainingVenue(
    double latitude,
    double longitude,
  ) async {
    final query = '[out:json][timeout:4];is_in($latitude,$longitude);out tags;';

    final completer = Completer<_VenueInfo?>();
    var remaining = _overpassMirrors.length;

    for (final mirror in _overpassMirrors) {
      _queryVenueMirror(mirror, query).then(
        (venue) {
          if (!completer.isCompleted && venue != null) {
            completer.complete(venue);
          } else {
            remaining--;
            if (remaining == 0 && !completer.isCompleted) {
              completer.complete(null);
            }
          }
        },
        onError: (_) {
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(null);
          }
        },
      );
    }

    return completer.future.timeout(
      const Duration(seconds: 4),
      onTimeout: () => null,
    );
  }

  Future<_VenueInfo?> _queryVenueMirror(String url, String query) async {
    final response = await _httpClient.post(
      Uri.parse(url),
      headers: const {
        'Content-Type': 'application/x-www-form-urlencoded',
        'User-Agent': 'WhereAmI-FlutterApp/1.0',
      },
      body: {'data': query},
    ).timeout(const Duration(seconds: 4));

    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    final elements = decoded['elements'];
    if (elements is! List) return null;

    _VenueInfo? best;
    var bestScore = -1;

    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final tags = raw['tags'] as Map<String, dynamic>? ?? const {};
      final name = (tags['name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;

      final candidate = _scoreOverpassVenue(tags, name);
      if (candidate != null && candidate.$2 > bestScore) {
        best = candidate.$1;
        bestScore = candidate.$2;
      }
    }
    return best;
  }

  (_VenueInfo, int)? _scoreOverpassVenue(
    Map<String, dynamic> tags,
    String name,
  ) {
    final shop = tags['shop'] as String?;
    final leisure = tags['leisure'] as String?;
    final office = tags['office'] as String?;
    final building = tags['building'] as String?;
    final amenity = tags['amenity'] as String?;
    final tourism = tags['tourism'] as String?;
    final landuse = tags['landuse'] as String?;

    if (shop == 'mall' || shop == 'department_store') {
      return (_VenueInfo(name, 'Mall'), 100);
    }
    if (leisure == 'park' || leisure == 'garden' || leisure == 'nature_reserve') {
      return (_VenueInfo(name, 'Park'), 95);
    }
    if (office != null && office.isNotEmpty) {
      return (_VenueInfo(name, 'Office'), 90);
    }
    if (tourism != null && tourism.isNotEmpty) {
      return (_VenueInfo(name, 'Attraction'), 85);
    }
    if (amenity != null && amenity.isNotEmpty) {
      return (_VenueInfo(name, 'Venue'), 80);
    }
    if (building != null && building.isNotEmpty) {
      return (_VenueInfo(name, 'Building'), 75);
    }
    if (landuse == 'commercial' ||
        landuse == 'retail' ||
        landuse == 'industrial') {
      return (_VenueInfo(name, 'Campus'), 60);
    }
    return null;
  }

  _VenueInfo? _pickNominatimVenue(
    Map<String, dynamic> data,
    Map<String, dynamic> address,
    String locality,
  ) {
    const addressVenueKeys = <(String, String)>[
      ('mall', 'Mall'),
      ('shop', 'Shop'),
      ('office', 'Office'),
      ('building', 'Building'),
      ('leisure', 'Park'),
      ('park', 'Park'),
      ('amenity', 'Venue'),
      ('tourism', 'Attraction'),
      ('commercial', 'Office / Campus'),
      ('retail', 'Shopping Area'),
      ('industrial', 'Campus'),
    ];

    for (final (key, type) in addressVenueKeys) {
      final value = address[key];
      if (value is String &&
          value.trim().isNotEmpty &&
          value.trim().toLowerCase() != locality.toLowerCase()) {
        return _VenueInfo(value.trim(), type);
      }
    }

    final name = (data['name'] as String?)?.trim();
    final category = (data['category'] as String?)?.trim();
    final type = (data['type'] as String?)?.trim();
    if (name != null &&
        name.isNotEmpty &&
        name.toLowerCase() != locality.toLowerCase()) {
      if (category == 'shop' || type == 'mall') {
        return _VenueInfo(name, 'Mall');
      }
      if (category == 'leisure' || type == 'park') {
        return _VenueInfo(name, 'Park');
      }
      if (category == 'office') {
        return _VenueInfo(name, 'Office');
      }
      if (category == 'building' ||
          category == 'amenity' ||
          category == 'tourism') {
        return _VenueInfo(name, 'Building');
      }
    }
    return null;
  }

  String? _pickClosestLocality(Map<String, dynamic> address) {
    const keys = [
      'neighbourhood',
      'quarter',
      'suburb',
      'village',
      'hamlet',
      'town',
      'city_district',
      'city',
      'county',
      'state_district',
      'state',
    ];
    for (final key in keys) {
      final value = address[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  Future<void> openAppSettings() async {
    await Geolocator.openAppSettings();
  }
}
