import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/nearby_place.dart';
import '../models/search_history_entry.dart';
import '../services/history_service.dart';
import '../services/interstitial_ad_service.dart';
import '../services/location_service.dart';
import '../services/places_service.dart';
import '../services/rewarded_ad_service.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ad_banner.dart';
import '../widgets/google_maps_icon.dart';
import 'history_screen.dart';
import 'subscription_screen.dart';

class HomeScreen extends StatefulWidget {
  final LocationService? locationService;
  final PlacesService? placesService;
  final HistoryService? historyService;
  final SubscriptionService? subscriptionService;
  final InterstitialAdService? interstitialAdService;
  final RewardedAdService? rewardedAdService;
  final bool enableRealAds;
  final Future<void> Function(NearbyPlace place)? onOpenPlaceDirections;
  final Future<void> Function(String text)? onShareLocation;
  final Future<void> Function(LocationResult location)? onSuggestMapEdit;
  final Future<void> Function(LocationResult location)? onOpenLocationInMaps;

  const HomeScreen({
    super.key,
    this.locationService,
    this.placesService,
    this.historyService,
    this.subscriptionService,
    this.interstitialAdService,
    this.rewardedAdService,
    this.enableRealAds = true,
    this.onOpenPlaceDirections,
    this.onShareLocation,
    this.onSuggestMapEdit,
    this.onOpenLocationInMaps,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late final LocationService _locationService;
  late final PlacesService _placesService;
  late final HistoryService _historyService;
  late final SubscriptionService _subscriptionService;
  late final bool _ownsSubscriptionService;
  late final InterstitialAdService _interstitialAdService;
  late final bool _ownsInterstitialAdService;
  late final RewardedAdService _rewardedAdService;
  late final bool _ownsRewardedAdService;
  late final AnimationController _pulseController;

  bool _hasSearched = false;
  bool _isLoadingLocation = false;
  bool _placesRequested = false;
  bool _isLoadingPlaces = false;
  String? _errorMessage;
  bool _openSettingsSuggested = false;

  LocationResult? _currentLocation;
  List<NearbyPlace> _places = [];
  String? _placesWarning;
  PlaceCategory? _selectedCategory;
  DateTime? _viewingTimestamp;
  int _historyCount = 0;
  String _appVersion = '2.7.1';

  @override
  void initState() {
    super.initState();
    _locationService = widget.locationService ?? LocationService();
    _placesService = widget.placesService ?? PlacesService();
    _historyService = widget.historyService ?? HistoryService();
    _ownsSubscriptionService = widget.subscriptionService == null;
    _subscriptionService =
        widget.subscriptionService ?? SubscriptionService();
    _ownsInterstitialAdService = widget.interstitialAdService == null;
    _interstitialAdService = widget.interstitialAdService ??
        InterstitialAdService(enableRealAds: widget.enableRealAds);
    _ownsRewardedAdService = widget.rewardedAdService == null;
    _rewardedAdService = widget.rewardedAdService ??
        RewardedAdService(enableRealAds: widget.enableRealAds);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _refreshHistoryCount();
    _loadAppVersion();
    if (_ownsSubscriptionService) {
      _subscriptionService.initialize();
    }
    if (!_subscriptionService.isSubscribed) {
      _interstitialAdService.preload();
      _rewardedAdService.preload();
    }
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      if (info.version.isNotEmpty) {
        setState(() {
          _appVersion = info.version;
        });
      }
    } catch (_) {
      // Keep fallback version in tests/unsupported platforms
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    if (_ownsSubscriptionService) {
      _subscriptionService.dispose();
    }
    if (_ownsInterstitialAdService) {
      _interstitialAdService.dispose();
    }
    if (_ownsRewardedAdService) {
      _rewardedAdService.dispose();
    }
    super.dispose();
  }

  Future<void> _refreshHistoryCount() async {
    final entries = await _historyService.loadHistory();
    if (!mounted) return;
    setState(() {
      _historyCount = entries.length;
    });
  }

  Future<void> _findWhereAmI() async {
    if (_isLoadingLocation) return;
    _pulseController.stop();

    setState(() {
      _hasSearched = true;
      _isLoadingLocation = true;
      _placesRequested = false;
      _isLoadingPlaces = false;
      _places = [];
      _errorMessage = null;
      _placesWarning = null;
      _openSettingsSuggested = false;
      _selectedCategory = null;
      _viewingTimestamp = null;
    });

    try {
      final location = await _locationService.detectCurrentLocation(
        useGoogleApis: true,
      );
      if (!mounted) return;
      setState(() {
        _currentLocation = location;
        _isLoadingLocation = false;
      });

      final entry = SearchHistoryEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        localityName: location.localityName,
        fullAddress: location.fullAddress,
        venueName: location.venueName,
        venueType: location.venueType,
        latitude: location.latitude,
        longitude: location.longitude,
        timestamp: DateTime.now(),
        places: const [],
      );
      final updated = await _historyService.addEntry(entry);
      if (!mounted) return;
      setState(() {
        _historyCount = updated.length;
      });
    } on LocationFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingLocation = false;
        _isLoadingPlaces = false;
        _errorMessage = e.message;
        _openSettingsSuggested = e.openSettingsSuggested;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingLocation = false;
        _isLoadingPlaces = false;
        _errorMessage =
            'Unable to get your current GPS location. Please try again.';
      });
    }
  }

  Future<void> _loadNearbyPlaces({bool forceGooglePlaces = false}) async {
    final location = _currentLocation;
    if (location == null || _isLoadingPlaces) return;

    if (!forceGooglePlaces) {
      await _interstitialAdService.maybeShowAd(
        isSubscribed: _subscriptionService.isSubscribed,
      );
      if (!mounted) return;
    }

    setState(() {
      _placesRequested = true;
      _isLoadingPlaces = true;
      _placesWarning = null;
      _selectedCategory = null;
    });

    try {
      final places = await _placesService.fetchNearbyPlaces(
        location.latitude,
        location.longitude,
        useGoogleApis: _subscriptionService.isSubscribed || forceGooglePlaces,
      );
      if (!mounted) return;
      setState(() {
        _places = places;
        _isLoadingPlaces = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _placesWarning =
            'Could not load nearby places right now. Check your internet connection and try again.';
        _isLoadingPlaces = false;
      });
    }
  }

  Future<void> _unlockGooglePlacesWithAd() async {
    final rewarded = await _rewardedAdService.showRewardedAd();
    if (!mounted) return;
    if (rewarded) {
      await _loadNearbyPlaces(forceGooglePlaces: true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ad not ready yet. Please try again in a moment.'),
        ),
      );
    }
  }

  Future<void> _openHistory() async {
    Navigator.of(context).pop(); // close drawer
    await _interstitialAdService.showAd(
      isSubscribed: _subscriptionService.isSubscribed,
    );
    if (!mounted) return;
    final selected = await Navigator.of(context).push<SearchHistoryEntry>(
      MaterialPageRoute(
        builder: (_) => HistoryScreen(
          historyService: _historyService,
          showAds: !_subscriptionService.isSubscribed,
          enableRealAds: widget.enableRealAds,
        ),
      ),
    );
    await _refreshHistoryCount();
    if (selected != null && mounted) {
      setState(() {
        _hasSearched = true;
        _isLoadingLocation = false;
        _placesRequested = selected.places.isNotEmpty;
        _isLoadingPlaces = false;
        _errorMessage = null;
        _placesWarning = null;
        _selectedCategory = null;
        _currentLocation = LocationResult(
          latitude: selected.latitude,
          longitude: selected.longitude,
          localityName: selected.localityName,
          fullAddress: selected.fullAddress,
          venueName: selected.venueName,
          venueType: selected.venueType,
        );
        _places = selected.places;
        _viewingTimestamp = selected.timestamp;
      });
    }
  }

  List<NearbyPlace> get _filteredPlaces {
    if (_selectedCategory == null) return _places;
    return _places.where((p) => p.category == _selectedCategory).toList();
  }

  Set<PlaceCategory> get _availableCategories {
    return _places.map((p) => p.category).toSet();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _subscriptionService,
      builder: (context, _) {
        final isSubscribed = _subscriptionService.isSubscribed;
        return Scaffold(
          key: _scaffoldKey,
          drawer: _buildDrawer(),
          body: SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: _hasSearched
                      ? _buildResultsArea()
                      : Stack(
                          children: [
                            _buildInitialPrompt(),
                            _buildAnimatedActionButton(),
                          ],
                        ),
                ),
                AdBanner(
                  showAds: !isSubscribed,
                  enableRealAds: widget.enableRealAds,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: AppColors.forestGreen,
        boxShadow: [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            key: const Key('menu_button'),
            icon: const Icon(Icons.menu_rounded, color: AppColors.white),
            tooltip: 'Menu',
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Text(
              'Where Am I?',
              style: TextStyle(
                color: AppColors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
          if (_hasSearched)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Tooltip(
                message: 'Check Again',
                child: Material(
                  color: AppColors.emeraldGreen,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: AppColors.white.withValues(alpha: 0.25),
                    ),
                  ),
                  child: InkWell(
                    key: const Key('where_am_i_button'),
                    onTap: _findWhereAmI,
                    customBorder: const StadiumBorder(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isLoadingLocation)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          else
                            const Icon(
                              Icons.my_location_rounded,
                              color: AppColors.white,
                              size: 16,
                            ),
                          const SizedBox(width: 6),
                          const Text(
                            'Locate',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInitialPrompt() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.softMint, AppColors.white],
        ),
      ),
    );
  }

  Widget _buildAnimatedActionButton() {
    final bool compact = _hasSearched;

    return AnimatedAlign(
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
      alignment: compact ? Alignment.topCenter : Alignment.center,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
        padding: compact ? const EdgeInsets.only(top: 12) : EdgeInsets.zero,
        child: Tooltip(
          message: compact ? 'Check Again' : 'Where Am I?',
          child: GestureDetector(
            key: const Key('where_am_i_button'),
            onTap: _findWhereAmI,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!compact)
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, _) {
                      final t = _pulseController.value;
                      return Container(
                        width: 204 + (t * 44),
                        height: 204 + (t * 44),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.leafGreen
                              .withValues(alpha: (1 - t) * 0.22),
                        ),
                      );
                    },
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeInOutCubic,
                  width: compact ? 102 : 204,
                  height: compact ? 102 : 204,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.leafGreen,
                        AppColors.emeraldGreen,
                        AppColors.forestGreen,
                      ],
                    ),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.85),
                      width: compact ? 3 : 5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.forestGreen
                            .withValues(alpha: compact ? 0.25 : 0.35),
                        blurRadius: compact ? 12 : 26,
                        offset: Offset(0, compact ? 4 : 10),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: compact
                              ? (_isLoadingLocation
                                  ? const SizedBox(
                                      key: ValueKey('compact_loading'),
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 3,
                                        color: AppColors.white,
                                      ),
                                    )
                                  : const Padding(
                                      key: ValueKey('compact_content'),
                                      padding: EdgeInsets.all(10),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.my_location_rounded,
                                            color: AppColors.white,
                                            size: 28,
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            'Where Am I?',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: AppColors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ))
                              : const Padding(
                                  key: ValueKey('big_content'),
                                  padding: EdgeInsets.all(16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.location_on_rounded,
                                        color: AppColors.white,
                                        size: 54,
                                      ),
                                      SizedBox(height: 10),
                                      Text(
                                        'Where Am I?',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Tap to locate',
                                        style: TextStyle(
                                          color: AppColors.mintTint,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultsArea() {
    if (_isLoadingLocation) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.emeraldGreen),
            SizedBox(height: 16),
            Text(
              'Finding your GPS location...',
              style: TextStyle(
                color: AppColors.textDark,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Matching closest locality & nearby places',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: AppColors.mintTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_off_rounded,
                      size: 32,
                      color: AppColors.forestGreen,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Location Unavailable',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _findWhereAmI,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try Again'),
                      ),
                      if (_openSettingsSuggested)
                        OutlinedButton.icon(
                          onPressed: _locationService.openAppSettings,
                          icon: const Icon(Icons.settings_rounded),
                          label: const Text('Open Settings'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final location = _currentLocation;
    if (location == null) return const SizedBox.shrink();

    final availableCategories = _availableCategories;
    final filtered = _filteredPlaces;

    return RefreshIndicator(
      color: AppColors.emeraldGreen,
      onRefresh: _findWhereAmI,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          _buildLocationCard(location),
          const SizedBox(height: 12),
          _buildShareButton(location),
          const SizedBox(height: 16),
          if (!_placesRequested) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('show_nearby_places_button'),
                onPressed: _loadNearbyPlaces,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emeraldGreen,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.explore_rounded, size: 20),
                label: const Text(
                  'Show Nearby Places',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (!_subscriptionService.isSubscribed) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('unlock_google_places_ad_button'),
                  onPressed: _unlockGooglePlacesWithAd,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.forestGreen,
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                  ),
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                  label: const Text(
                    'Unlock Google Places once (Watch Ad)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ]
          else ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Text(
                  'Popular Nearby Places',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const Spacer(),
                if (!_isLoadingPlaces)
                  Text(
                    '${filtered.length} found',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.emeraldGreen,
                    ),
                  ),
              ],
            ),
            if (availableCategories.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _selectedCategory == null,
                        onSelected: (_) {
                          setState(() => _selectedCategory = null);
                        },
                      ),
                    ),
                    ...PlaceCategory.values
                        .where(availableCategories.contains)
                        .map(
                          (cat) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              avatar: Icon(
                                cat.icon,
                                size: 16,
                                color: _selectedCategory == cat
                                    ? AppColors.white
                                    : AppColors.emeraldGreen,
                              ),
                              label: Text(cat.label),
                              selected: _selectedCategory == cat,
                              onSelected: (_) {
                                setState(() {
                                  _selectedCategory =
                                      _selectedCategory == cat ? null : cat;
                                });
                              },
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (_isLoadingPlaces)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.emeraldGreen),
                      SizedBox(height: 12),
                      Text(
                        'Discovering nearby temples, hotels, hospitals & more...',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              )
            else if (_placesWarning != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.wifi_off_rounded,
                        color: AppColors.emeraldGreen,
                        size: 36,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _placesWarning!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _loadNearbyPlaces,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            else if (filtered.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.explore_off_rounded,
                        color: AppColors.emeraldGreen,
                        size: 36,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No places found in this category nearby.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (var i = 0; i < filtered.length; i++) ...[
                _buildPlaceTile(filtered[i]),
                if (!_subscriptionService.isSubscribed && (i + 1) % 5 == 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AdBanner(
                        showAds: true,
                        enableRealAds: widget.enableRealAds,
                      ),
                    ),
                  ),
              ],
          ],
        ],
      ),
    );
  }

  Widget _buildLocationCard(LocationResult location) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.forestGreen, AppColors.emeraldGreen],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.forestGreen.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.white,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _viewingTimestamp == null
                          ? 'CURRENT LOCALITY'
                          : 'SAVED HISTORY',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}',
                style: const TextStyle(
                  color: AppColors.mintTint,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            location.localityName,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              height: 1.15,
            ),
          ),
          if (location.venueName != null &&
              location.venueName!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _venueIcon(location.venueType),
                    color: AppColors.white,
                    size: 16,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Mostly you are inside ${location.venueName!}',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (location.fullAddress.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              location.fullAddress,
              style: const TextStyle(
                color: AppColors.mintTint,
                fontSize: 13.5,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 12),
          InkWell(
            key: const Key('suggest_map_edit_button'),
            onTap: () => _openMapForEdit(location),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.edit_location_alt_outlined,
                    color: AppColors.mintTint,
                    size: 15,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Wrong place? Suggest edit in Google Maps',
                    style: TextStyle(
                      color: AppColors.mintTint,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.mintTint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openMapForEdit(LocationResult location) async {
    if (widget.onSuggestMapEdit != null) {
      await widget.onSuggestMapEdit!(location);
      return;
    }

    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${location.latitude},${location.longitude}',
    });

    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Google Maps.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  Widget _buildShareButton(LocationResult location) {
    final buttonStyle = OutlinedButton.styleFrom(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.forestGreen,
      side: const BorderSide(color: AppColors.borderGreen, width: 1.2),
      padding: const EdgeInsets.symmetric(vertical: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    );

    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: 'Share my location',
            child: OutlinedButton(
              key: const Key('share_location_button'),
              onPressed: () => _shareCurrentLocation(location),
              style: buttonStyle,
              child: const Icon(Icons.share_rounded, size: 22),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Tooltip(
            message: 'Open in Google Maps',
            child: OutlinedButton(
              key: const Key('open_in_maps_button'),
              onPressed: () => _openLocationInMaps(location),
              style: buttonStyle,
              child: const GoogleMapsIcon(size: 24),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openLocationInMaps(LocationResult location) async {
    if (widget.onOpenLocationInMaps != null) {
      await widget.onOpenLocationInMaps!(location);
    } else {
      final uri = Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': '${location.latitude},${location.longitude}',
      });

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Google Maps.'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
    }

    if (!mounted) return;
    await _interstitialAdService.showAd(
      isSubscribed: _subscriptionService.isSubscribed,
    );
  }

  Future<void> _shareCurrentLocation(LocationResult location) async {
    final message = _buildShareMessage(location);
    if (widget.onShareLocation != null) {
      await widget.onShareLocation!(message);
    } else {
      await SharePlus.instance.share(ShareParams(text: message));
    }

    if (!mounted) return;
    await _interstitialAdService.showAd(
      isSubscribed: _subscriptionService.isSubscribed,
    );
  }

  String _buildShareMessage(LocationResult location) {
    final buffer = StringBuffer();
    if (location.venueName != null && location.venueName!.isNotEmpty) {
      buffer.writeln(
        "Hey! I'm currently around ${location.localityName} (mostly inside ${location.venueName!}).",
      );
    } else {
      buffer.writeln("Hey! I'm currently around ${location.localityName}.");
    }
    if (location.fullAddress.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Address: ${location.fullAddress}');
    }
    final coords =
        '${location.latitude.toStringAsFixed(6)}, ${location.longitude.toStringAsFixed(6)}';
    buffer.writeln('GPS: $coords');
    buffer.write(
      'Google Maps: https://maps.google.com/?q=${location.latitude},${location.longitude}',
    );
    return buffer.toString();
  }

  IconData _venueIcon(String? venueType) {
    switch (venueType) {
      case 'Mall':
      case 'Shop':
      case 'Shopping Area':
        return Icons.local_mall_rounded;
      case 'Park':
        return Icons.park_rounded;
      case 'Office':
      case 'Office / Campus':
      case 'Campus':
        return Icons.business_rounded;
      default:
        return Icons.apartment_rounded;
    }
  }

  Future<void> _openDirections(NearbyPlace place) async {
    if (widget.onOpenPlaceDirections != null) {
      await widget.onOpenPlaceDirections!(place);
      return;
    }

    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${place.latitude},${place.longitude}',
    });

    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Google Maps for directions.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  Widget _buildPlaceTile(NearbyPlace place) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDirections(place),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: AppColors.mintTint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        place.category.icon,
                        color: AppColors.emeraldGreen,
                        size: 20,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softMint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderGreen),
                      ),
                      child: Text(
                        place.formattedDistance,
                        style: const TextStyle(
                          color: AppColors.forestGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.directions_rounded,
                      color: AppColors.emeraldGreen,
                      size: 22,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  place.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  place.subtitle ?? place.category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: AppColors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.forestGreen, AppColors.emeraldGreen],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.white,
                  child: Icon(
                    Icons.location_on_rounded,
                    color: AppColors.emeraldGreen,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Where Am I?',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Version $_appVersion',
                  style: const TextStyle(
                    color: AppColors.mintTint,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Private • No account required',
                  style: TextStyle(
                    color: AppColors.mintTint,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(
              Icons.my_location_rounded,
              color: AppColors.emeraldGreen,
            ),
            title: const Text(
              'Check Current Location',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () {
              Navigator.of(context).pop();
              _findWhereAmI();
            },
          ),
          ListTile(
            key: const Key('drawer_history_tile'),
            leading: const Icon(
              Icons.history_rounded,
              color: AppColors.emeraldGreen,
            ),
            title: const Text(
              'Search History',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: _historyCount > 0
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mintTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$_historyCount',
                      style: const TextStyle(
                        color: AppColors.forestGreen,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  )
                : null,
            onTap: _openHistory,
          ),
          ListTile(
            key: const Key('drawer_subscription_tile'),
            leading: Icon(
              _subscriptionService.isSubscribed
                  ? Icons.verified_rounded
                  : Icons.workspace_premium_rounded,
              color: AppColors.proGold,
            ),
            title: Text(
              _subscriptionService.isSubscribed
                  ? 'Where Am I? Pro'
                  : 'Upgrade to Pro',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              _subscriptionService.isSubscribed
                  ? 'Ad-free • Google Maps precision'
                  : 'Ad-free & Google Maps precision',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SubscriptionScreen(
                    subscriptionService: _subscriptionService,
                  ),
                ),
              );
            },
          ),
          const Divider(height: 24),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'All search history is stored locally on your phone. Nothing is tied to any user login.',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Developed by',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Vinod Kumar Kayartaya',
                      style: TextStyle(
                        color: AppColors.textDark,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    InkWell(
                      onTap: () => launchUrl(
                        Uri.parse('https://vinod.co'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text(
                        'https://vinod.co',
                        style: TextStyle(
                          color: AppColors.emeraldGreen,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.emeraldGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
