import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SubscriptionService extends ChangeNotifier {
  static const String _prefSubscribedKey = 'whereami_subscription_active_v1';
  static const String _prefProductKey = 'whereami_subscription_product_v1';

  static const String _envProductIds = String.fromEnvironment(
    'SUBSCRIPTION_PRODUCT_IDS',
    defaultValue: 'whereami_pro_monthly,whereami_pro_yearly',
  );

  static Set<String> get productIds => _envProductIds
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet();

  final bool enableStore;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  bool _isSubscribed;
  String? _activeProductId;
  bool _storeAvailable = false;
  bool _isLoading = false;
  String? _errorMessage;
  List<ProductDetails> _products = [];

  SubscriptionService({
    bool initialSubscribed = false,
    this.enableStore = true,
  }) : _isSubscribed = initialSubscribed;

  bool get isSubscribed => _isSubscribed;
  String? get activeProductId => _activeProductId;
  bool get storeAvailable => _storeAvailable;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ProductDetails> get products => List.unmodifiable(_products);

  Future<void> initialize() async {
    await _loadCachedStatus();

    if (!enableStore || kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    try {
      final iap = InAppPurchase.instance;
      _storeAvailable = await iap.isAvailable();
      if (!_storeAvailable) {
        notifyListeners();
        return;
      }

      _purchaseSub?.cancel();
      _purchaseSub = iap.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (Object error) {
          _errorMessage = 'Billing error: $error';
          _isLoading = false;
          notifyListeners();
        },
      );

      await loadProducts();
    } catch (_) {
      _storeAvailable = false;
      notifyListeners();
    }
  }

  Future<void> _loadCachedStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getBool(_prefSubscribedKey);
      if (cached != null) {
        _isSubscribed = cached;
        _activeProductId = prefs.getString(_prefProductKey);
        notifyListeners();
      }
    } catch (_) {
      // Ignore storage errors
    }
  }

  Future<void> _saveCachedStatus(bool subscribed, String? productId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefSubscribedKey, subscribed);
      if (productId != null) {
        await prefs.setString(_prefProductKey, productId);
      } else {
        await prefs.remove(_prefProductKey);
      }
    } catch (_) {
      // Ignore storage errors
    }
  }

  Future<void> loadProducts() async {
    if (!_storeAvailable) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response =
          await InAppPurchase.instance.queryProductDetails(productIds);
      _products = response.productDetails;
      if (response.error != null) {
        _errorMessage = response.error!.message;
      }
    } catch (e) {
      _errorMessage = 'Unable to load subscription plans.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> buySubscription(ProductDetails product) async {
    if (!_storeAvailable) {
      _errorMessage = 'Play Store billing is unavailable on this device.';
      notifyListeners();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final param = PurchaseParam(productDetails: product);
      await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    } catch (e) {
      _errorMessage = 'Could not start purchase: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> restorePurchases() async {
    if (!_storeAvailable) {
      _errorMessage = 'Play Store billing is unavailable on this device.';
      notifyListeners();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (e) {
      _errorMessage = 'Could not restore purchases: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _handlePurchaseUpdates(
    List<PurchaseDetails> purchases,
  ) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) {
        _isLoading = true;
        notifyListeners();
      } else if (purchase.status == PurchaseStatus.error) {
        _errorMessage =
            purchase.error?.message ?? 'Purchase failed. Please try again.';
        _isLoading = false;
        notifyListeners();
      } else if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        _isSubscribed = true;
        _activeProductId = purchase.productID;
        _isLoading = false;
        _errorMessage = null;
        await _saveCachedStatus(true, purchase.productID);
        notifyListeners();
      } else if (purchase.status == PurchaseStatus.canceled) {
        _isLoading = false;
        notifyListeners();
      }

      if (purchase.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(purchase);
        } catch (_) {
          // Ignore completion errors
        }
      }
    }
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    super.dispose();
  }
}
