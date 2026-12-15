import 'dart:convert';
import 'package:geocoding/geocoding.dart' as native_geocoding;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationResult {
  final double latitude;
  final double longitude;
  final String localityName;
  final String fullAddress;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.localityName,
    required this.fullAddress,
  });
}

class LocationFailure implements Exception {
  final String message;
  final bool openSettingsSuggested;

  const LocationFailure(this.message, {this.openSettingsSuggested = false});

  @override
  String toString() => message;
}

class LocationService {
  final http.Client _httpClient;

  LocationService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  Future<LocationResult> detectCurrentLocation() async {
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

    return resolveLocality(position.latitude, position.longitude);
  }

  Future<LocationResult> resolveLocality(
    double latitude,
    double longitude,
  ) async {
    // Primary: OpenStreetMap Nominatim for accurate village/area/locality matching
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': latitude.toStringAsFixed(6),
        'lon': longitude.toStringAsFixed(6),
        'zoom': '16',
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

        final locality = _pickClosestLocality(address) ??
            (data['name'] as String?)?.trim() ??
            '';
        final displayName = (data['display_name'] as String?)?.trim() ?? '';

        if (locality.isNotEmpty) {
          return LocationResult(
            latitude: latitude,
            longitude: longitude,
            localityName: locality,
            fullAddress: displayName.isNotEmpty ? displayName : locality,
          );
        }
      }
    } catch (_) {
      // Fall through to native geocoder
    }

    // Secondary: Native platform geocoder (Android/iOS)
    try {
      final placemarks = await native_geocoding.Geocoding()
          .placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final candidates = [
          place.subLocality,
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
        );
      }
    } catch (_) {
      // Fall through to coordinate fallback
    }

    final coords =
        '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';
    return LocationResult(
      latitude: latitude,
      longitude: longitude,
      localityName: 'Current Location',
      fullAddress: 'GPS Coordinates: $coords',
    );
  }

  String? _pickClosestLocality(Map<String, dynamic> address) {
    const keys = [
      'neighbourhood',
      'suburb',
      'quarter',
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
