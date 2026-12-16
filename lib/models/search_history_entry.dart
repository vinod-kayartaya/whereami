import 'nearby_place.dart';

class SearchHistoryEntry {
  final String id;
  final String localityName;
  final String fullAddress;
  final String? venueName;
  final String? venueType;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final List<NearbyPlace> places;

  const SearchHistoryEntry({
    required this.id,
    required this.localityName,
    required this.fullAddress,
    this.venueName,
    this.venueType,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.places,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'localityName': localityName,
        'fullAddress': fullAddress,
        'venueName': venueName,
        'venueType': venueType,
        'latitude': latitude,
        'longitude': longitude,
        'timestamp': timestamp.toIso8601String(),
        'places': places.map((p) => p.toJson()).toList(),
      };

  factory SearchHistoryEntry.fromJson(Map<String, dynamic> json) {
    final rawPlaces = json['places'] as List<dynamic>? ?? const [];
    return SearchHistoryEntry(
      id: json['id'] as String? ?? '',
      localityName: json['localityName'] as String? ?? 'Unknown Location',
      fullAddress: json['fullAddress'] as String? ?? '',
      venueName: json['venueName'] as String?,
      venueType: json['venueType'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      places: rawPlaces
          .whereType<Map<String, dynamic>>()
          .map(NearbyPlace.fromJson)
          .toList(),
    );
  }
}
