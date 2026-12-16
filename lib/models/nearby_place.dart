import 'package:flutter/material.dart';

enum PlaceCategory {
  temple,
  medical,
  hospital,
  hotel,
  tourist,
  shop,
  restaurant,
  other,
}

extension PlaceCategoryInfo on PlaceCategory {
  String get label {
    switch (this) {
      case PlaceCategory.temple:
        return 'Temple & Worship';
      case PlaceCategory.medical:
        return 'Medical Shop';
      case PlaceCategory.hospital:
        return 'Hospital & Clinic';
      case PlaceCategory.hotel:
        return 'Hotel & Stay';
      case PlaceCategory.tourist:
        return 'Tourist Place';
      case PlaceCategory.shop:
        return 'Shop & Market';
      case PlaceCategory.restaurant:
        return 'Food & Dining';
      case PlaceCategory.other:
        return 'Landmark';
    }
  }

  IconData get icon {
    switch (this) {
      case PlaceCategory.temple:
        return Icons.temple_hindu_rounded;
      case PlaceCategory.medical:
        return Icons.local_pharmacy_rounded;
      case PlaceCategory.hospital:
        return Icons.local_hospital_rounded;
      case PlaceCategory.hotel:
        return Icons.hotel_rounded;
      case PlaceCategory.tourist:
        return Icons.photo_camera_rounded;
      case PlaceCategory.shop:
        return Icons.storefront_rounded;
      case PlaceCategory.restaurant:
        return Icons.restaurant_rounded;
      case PlaceCategory.other:
        return Icons.place_rounded;
    }
  }
}

class NearbyPlace {
  final String id;
  final String name;
  final PlaceCategory category;
  final double distanceMeters;
  final double latitude;
  final double longitude;
  final String? subtitle;

  const NearbyPlace({
    required this.id,
    required this.name,
    required this.category,
    required this.distanceMeters,
    required this.latitude,
    required this.longitude,
    this.subtitle,
  });

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'distanceMeters': distanceMeters,
        'latitude': latitude,
        'longitude': longitude,
        'subtitle': subtitle,
      };

  factory NearbyPlace.fromJson(Map<String, dynamic> json) {
    final categoryName = json['category'] as String? ?? 'other';
    final category = PlaceCategory.values.firstWhere(
      (c) => c.name == categoryName,
      orElse: () => PlaceCategory.other,
    );
    return NearbyPlace(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unknown Place',
      category: category,
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      subtitle: json['subtitle'] as String?,
    );
  }
}
