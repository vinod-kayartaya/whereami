import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whereami/main.dart';
import 'package:whereami/models/nearby_place.dart';
import 'package:whereami/models/search_history_entry.dart';
import 'package:whereami/screens/history_screen.dart';
import 'package:whereami/screens/home_screen.dart';
import 'package:whereami/screens/splash_screen.dart';
import 'package:whereami/services/history_service.dart';
import 'package:whereami/services/interstitial_ad_service.dart';
import 'package:whereami/services/location_service.dart';
import 'package:whereami/services/places_service.dart';
import 'package:whereami/services/rewarded_ad_service.dart';
import 'package:whereami/services/subscription_service.dart';

class _FakeLocationService extends LocationService {
  final LocationResult result;
  bool? lastUseGoogleApis;

  _FakeLocationService(this.result);

  @override
  Future<LocationResult> detectCurrentLocation({
    bool useGoogleApis = false,
  }) async {
    lastUseGoogleApis = useGoogleApis;
    return result;
  }
}

class _FakePlacesService extends PlacesService {
  final List<NearbyPlace> places;
  bool? lastUseGoogleApis;
  int callCount = 0;

  _FakePlacesService(this.places);

  @override
  Future<List<NearbyPlace>> fetchNearbyPlaces(
    double latitude,
    double longitude, {
    int radiusMeters = 2500,
    int limit = 30,
    bool useGoogleApis = false,
  }) async {
    callCount++;
    lastUseGoogleApis = useGoogleApis;
    return places;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const sampleLocation = LocationResult(
    latitude: 12.9716,
    longitude: 77.5946,
    localityName: 'Indiranagar',
    fullAddress: 'Indiranagar, Bengaluru, Karnataka, India',
    venueName: 'Emerald Tech Park',
    venueType: 'Office / Campus',
  );

  const samplePlaces = [
    NearbyPlace(
      id: 'p1',
      name: 'Sri Someshwara Temple',
      category: PlaceCategory.temple,
      distanceMeters: 240,
      latitude: 12.972,
      longitude: 77.595,
      subtitle: 'Hindu place of worship',
    ),
    NearbyPlace(
      id: 'p2',
      name: 'Apollo Medical Shop',
      category: PlaceCategory.medical,
      distanceMeters: 380,
      latitude: 12.973,
      longitude: 77.596,
      subtitle: 'Medical Shop',
    ),
    NearbyPlace(
      id: 'p3',
      name: 'Green Valley Hospital',
      category: PlaceCategory.hospital,
      distanceMeters: 620,
      latitude: 12.975,
      longitude: 77.598,
      subtitle: 'Hospital & Clinic',
    ),
    NearbyPlace(
      id: 'p4',
      name: 'Emerald Residency Hotel',
      category: PlaceCategory.hotel,
      distanceMeters: 1250,
      latitude: 12.980,
      longitude: 77.600,
      subtitle: '100 Feet Road',
    ),
  ];

  testWidgets('Shows big Where Am I? button initially and moves to top-right after tap',
      (WidgetTester tester) async {
    NearbyPlace? directedPlace;
    String? sharedText;
    LocationResult? editedLocation;
    LocationResult? openedMapLocation;
    final locationService = _FakeLocationService(sampleLocation);
    final placesService = _FakePlacesService(samplePlaces);
    final subscriptionService = SubscriptionService(
      initialSubscribed: false,
      enableStore: false,
    );
    final adService = InterstitialAdService(enableRealAds: false);

    await tester.pumpWidget(
      WhereAmIApp(
        homeOverride: HomeScreen(
          locationService: locationService,
          placesService: placesService,
          historyService: HistoryService(),
          subscriptionService: subscriptionService,
          interstitialAdService: adService,
          enableRealAds: false,
          onOpenPlaceDirections: (place) async {
            directedPlace = place;
          },
          onShareLocation: (text) async {
            sharedText = text;
          },
          onSuggestMapEdit: (loc) async {
            editedLocation = loc;
          },
          onOpenLocationInMaps: (loc) async {
            openedMapLocation = loc;
          },
        ),
      ),
    );
    await tester.pump();

    // Free users see the ad banner
    expect(find.byKey(const Key('free_user_ad_banner')), findsOneWidget);

    final buttonFinder = find.byKey(const Key('where_am_i_button'));
    expect(buttonFinder, findsOneWidget);
    expect(find.text('Tap to locate'), findsOneWidget);
    expect(find.text('No login required • Stored on your phone'), findsNothing);

    final initialSize = tester.getSize(buttonFinder);
    expect(initialSize.width, greaterThanOrEqualTo(200));

    await tester.tap(buttonFinder);
    await tester.pumpAndSettle();

    // All users use Google Location API, and places are not fetched yet
    expect(locationService.lastUseGoogleApis, isTrue);
    expect(placesService.callCount, 0);

    expect(find.text('Indiranagar'), findsOneWidget);
    expect(
      find.text('Mostly you are inside Emerald Tech Park'),
      findsOneWidget,
    );
    expect(find.text('Share My Location'), findsNothing);

    await tester.tap(find.byKey(const Key('suggest_map_edit_button')));
    await tester.pumpAndSettle();
    expect(editedLocation?.localityName, 'Indiranagar');

    await tester.tap(find.byKey(const Key('share_location_button')));
    await tester.pumpAndSettle();
    expect(sharedText, contains("Hey! I'm currently around Indiranagar"));
    expect(sharedText, contains('mostly inside Emerald Tech Park'));
    expect(sharedText, contains('12.971600, 77.594600'));
    expect(sharedText, contains('https://maps.google.com/?q=12.9716,77.5946'));
    expect(adService.shownCount, 1);

    await tester.tap(find.byKey(const Key('open_in_maps_button')));
    await tester.pumpAndSettle();
    expect(openedMapLocation?.localityName, 'Indiranagar');
    // Still 1 because of 60s global cooldown preventing back-to-back popups
    expect(adService.shownCount, 1);

    // Free users see the opt-in rewarded ad button to unlock Google Places once
    expect(find.byKey(const Key('unlock_google_places_ad_button')), findsOneWidget);

    // Tap Show Nearby Places to trigger places lookup (1st click: no ad)
    await tester.scrollUntilVisible(
      find.byKey(const Key('show_nearby_places_button')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('show_nearby_places_button')));
    await tester.pumpAndSettle();
    expect(placesService.callCount, 1);
    expect(placesService.lastUseGoogleApis, isFalse);
    expect(adService.shownCount, 1);

    await tester.scrollUntilVisible(
      find.text('Sri Someshwara Temple'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sri Someshwara Temple'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Apollo Medical Shop'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Apollo Medical Shop'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Green Valley Hospital'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Green Valley Hospital'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Emerald Residency Hotel'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Emerald Residency Hotel'), findsOneWidget);

    // Button shrank and docked into the top-right of the AppBar
    final compactSize = tester.getSize(buttonFinder);
    expect(compactSize.width, lessThan(initialSize.width * 0.7));
    final compactCenter = tester.getCenter(buttonFinder);
    expect(compactCenter.dx, greaterThan(600));
    expect(compactCenter.dy, lessThan(64));

    // Tapping a place opens Google Maps directions for it
    await tester.tap(find.text('Apollo Medical Shop'));
    await tester.pumpAndSettle();
    expect(directedPlace?.id, 'p2');

    // Category filter chip works
    await tester.scrollUntilVisible(
      find.text('Temple & Worship'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Temple & Worship'));
    await tester.pumpAndSettle();
    expect(find.text('Sri Someshwara Temple'), findsOneWidget);
    expect(find.text('Apollo Medical Shop'), findsNothing);
    expect(find.text('Green Valley Hospital'), findsNothing);
  });

  testWidgets('Subscribed users get Google APIs and no ads',
      (WidgetTester tester) async {
    final locationService = _FakeLocationService(sampleLocation);
    final placesService = _FakePlacesService(samplePlaces);
    final subscriptionService = SubscriptionService(
      initialSubscribed: true,
      enableStore: false,
    );

    await tester.pumpWidget(
      WhereAmIApp(
        homeOverride: HomeScreen(
          locationService: locationService,
          placesService: placesService,
          historyService: HistoryService(),
          subscriptionService: subscriptionService,
          enableRealAds: false,
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('free_user_ad_banner')), findsNothing);

    await tester.tap(find.byKey(const Key('where_am_i_button')));
    await tester.pumpAndSettle();

    expect(locationService.lastUseGoogleApis, isTrue);
    expect(placesService.callCount, 0);

    await tester.scrollUntilVisible(
      find.byKey(const Key('show_nearby_places_button')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('show_nearby_places_button')));
    await tester.pumpAndSettle();
    expect(placesService.callCount, 1);
    expect(placesService.lastUseGoogleApis, isTrue);
  });

  testWidgets('History is saved locally and manageable from the menu',
      (WidgetTester tester) async {
    final historyService = HistoryService();

    await tester.pumpWidget(
      WhereAmIApp(
        homeOverride: HomeScreen(
          locationService: _FakeLocationService(sampleLocation),
          placesService: _FakePlacesService(samplePlaces),
          historyService: historyService,
          subscriptionService: SubscriptionService(
            initialSubscribed: false,
            enableStore: false,
          ),
          enableRealAds: false,
        ),
      ),
    );
    await tester.pump();

    // Perform a search so it gets saved
    await tester.tap(find.byKey(const Key('where_am_i_button')));
    await tester.pumpAndSettle();

    // Add a second history entry to test multi-select / clear
    await historyService.addEntry(
      SearchHistoryEntry(
        id: 'old-1',
        localityName: 'MG Road',
        fullAddress: 'MG Road, Bengaluru',
        latitude: 12.975,
        longitude: 77.606,
        timestamp: DateTime(2026, 12, 14, 10, 30),
        places: const [],
      ),
    );

    // Open menu drawer and go to Search History
    await tester.tap(find.byKey(const Key('menu_button')));
    await tester.pumpAndSettle();
    expect(find.text('Version 2.7.0'), findsOneWidget);
    await tester.tap(find.byKey(const Key('drawer_subscription_tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('free_vs_pro_table')), findsOneWidget);
    expect(find.text('Free vs. Pro Comparison'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer_history_tile')));
    await tester.pumpAndSettle();

    expect(find.text('Search History'), findsOneWidget);
    expect(find.text('Indiranagar'), findsOneWidget);
    expect(find.text('MG Road'), findsOneWidget);

    // Tapping an entry returns to HomeScreen and displays it
    await tester.tap(find.text('MG Road'));
    await tester.pumpAndSettle();
    expect(find.text('SAVED HISTORY'), findsOneWidget);
    expect(find.text('MG Road'), findsOneWidget);
  });

  testWidgets('SplashScreen transitions to next screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const WhereAmIApp(
        homeOverride: SplashScreen(
          duration: Duration(milliseconds: 200),
          nextScreen: Scaffold(body: Center(child: Text('Ready'))),
        ),
      ),
    );

    expect(find.text('Where Am I?'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
  });

  test('InterstitialAdService respects 60s global cooldown and 3-click rule for free users, never for subscribers',
      () async {
    final freeAdService = InterstitialAdService(
      enableRealAds: false,
      actionsPerAd: 3,
      minCooldown: const Duration(seconds: 60),
    );
    final baseTime = DateTime(2026, 12, 26, 10, 0);

    // maybeShowAd triggers on 3rd click
    expect(await freeAdService.maybeShowAd(isSubscribed: false, now: baseTime), isFalse);
    expect(await freeAdService.maybeShowAd(isSubscribed: false, now: baseTime.add(const Duration(seconds: 5))), isFalse);
    expect(await freeAdService.maybeShowAd(isSubscribed: false, now: baseTime.add(const Duration(seconds: 10))), isTrue);
    expect(freeAdService.shownCount, 1);

    // showAd within 60s cooldown is suppressed
    expect(await freeAdService.showAd(isSubscribed: false, now: baseTime.add(const Duration(seconds: 25))), isFalse);
    expect(freeAdService.shownCount, 1);

    // showAd after 60s cooldown succeeds
    expect(await freeAdService.showAd(isSubscribed: false, now: baseTime.add(const Duration(seconds: 75))), isTrue);
    expect(freeAdService.shownCount, 2);

    // Subscribers never see interstitial ads
    final proAdService = InterstitialAdService(
      enableRealAds: false,
      actionsPerAd: 3,
    );
    for (var i = 0; i < 6; i++) {
      expect(await proAdService.maybeShowAd(isSubscribed: true, now: baseTime.add(Duration(minutes: i * 5))), isFalse);
      expect(await proAdService.showAd(isSubscribed: true, now: baseTime.add(Duration(minutes: i * 5 + 1))), isFalse);
    }
    expect(proAdService.shownCount, 0);
  });

  testWidgets('Free user can watch rewarded ad to unlock Google Places for one lookup',
      (WidgetTester tester) async {
    final locationService = _FakeLocationService(sampleLocation);
    final placesService = _FakePlacesService(samplePlaces);
    final rewardedAdService = RewardedAdService(enableRealAds: false);
    final subscriptionService = SubscriptionService(
      initialSubscribed: false,
      enableStore: false,
    );

    await tester.pumpWidget(
      WhereAmIApp(
        homeOverride: HomeScreen(
          locationService: locationService,
          placesService: placesService,
          historyService: HistoryService(),
          subscriptionService: subscriptionService,
          rewardedAdService: rewardedAdService,
          enableRealAds: false,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('where_am_i_button')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('unlock_google_places_ad_button')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('unlock_google_places_ad_button')));
    await tester.pumpAndSettle();

    expect(rewardedAdService.rewardedCount, 1);
    expect(placesService.callCount, 1);
    expect(placesService.lastUseGoogleApis, isTrue);
  });

  testWidgets('HistoryScreen blends banner ads every 4th row for free users and hides ads for subscribers',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final historyService = HistoryService();
    for (var i = 1; i <= 5; i++) {
      await historyService.addEntry(
        SearchHistoryEntry(
          id: 'h$i',
          localityName: 'Place $i',
          fullAddress: 'Address $i',
          latitude: 12.97 + i * 0.001,
          longitude: 77.59 + i * 0.001,
          timestamp: DateTime(2026, 12, 24, 10, i),
          places: const [],
        ),
      );
    }

    // Free user: 5 entries -> 1 blended banner ad after 4th entry
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryScreen(
          historyService: historyService,
          showAds: true,
          enableRealAds: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('free_user_ad_banner')), findsOneWidget);
    expect(find.text('Place 5'), findsOneWidget);
    expect(find.text('Place 2'), findsOneWidget);

    // Paid subscriber: 0 banner ads
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryScreen(
          historyService: historyService,
          showAds: false,
          enableRealAds: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('free_user_ad_banner')), findsNothing);
  });
}
