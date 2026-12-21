import 'package:flutter/material.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';

class SubscriptionScreen extends StatelessWidget {
  final SubscriptionService subscriptionService;

  const SubscriptionScreen({
    super.key,
    required this.subscriptionService,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Where Am I? Pro'),
      ),
      body: ListenableBuilder(
        listenable: subscriptionService,
        builder: (context, _) {
          final isPro = subscriptionService.isSubscribed;
          final products = subscriptionService.products;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.forestGreen, AppColors.emeraldGreen],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isPro ? 'ACTIVE SUBSCRIPTION' : 'OPTIONAL UPGRADE',
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isPro
                          ? 'You are on Where Am I? Pro'
                          : 'Upgrade to Where Am I? Pro',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isPro
                          ? 'Thank you for supporting the app! You have ad-free access and Google Maps precision.'
                          : 'The app is free to use with OpenStreetMap and ads. Subscribe anytime for ad-free lookups and Google Maps precision.',
                      style: const TextStyle(
                        color: AppColors.mintTint,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'What you get with Pro',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 10),
              _benefitTile(
                Icons.location_city_rounded,
                'Google Maps Precision',
                'Uses Google Geocoding & Google Places API for exact building, campus, and apartment names.',
              ),
              _benefitTile(
                Icons.block_rounded,
                'Ad-Free Experience',
                'Removes all banner ads across the app.',
              ),
              _benefitTile(
                Icons.explore_rounded,
                'Enhanced Nearby Places',
                'Discover nearby temples, medical shops, hospitals, hotels, and restaurants via Google Places.',
              ),
              const SizedBox(height: 16),
              if (subscriptionService.errorMessage != null) ...[
                Card(
                  color: AppColors.mintTint,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      subscriptionService.errorMessage!,
                      style: const TextStyle(
                        color: AppColors.forestGreen,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (!isPro) ...[
                if (subscriptionService.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.emeraldGreen,
                      ),
                    ),
                  )
                else if (products.isNotEmpty)
                  ...products.map(
                    (product) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          title: Text(
                            product.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                          subtitle: Text(
                            product.description,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                            ),
                          ),
                          trailing: FilledButton(
                            onPressed: () =>
                                subscriptionService.buySubscription(product),
                            child: Text(product.price),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.store_mall_directory_outlined,
                            color: AppColors.emeraldGreen,
                            size: 32,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Subscription plans are not available right now.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subscriptionService.storeAvailable
                                ? 'Configure subscription products (${SubscriptionService.productIds.join(', ')}) in Google Play Console.'
                                : 'Google Play Billing is unavailable on this device or build.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: subscriptionService.loadProducts,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Refresh Plans'),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: subscriptionService.restorePurchases,
                  icon: const Icon(Icons.restore_rounded),
                  label: const Text('Restore Previous Purchase'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _benefitTile(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppColors.mintTint,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.emeraldGreen, size: 22),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
