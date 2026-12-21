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
                        color: AppColors.proGoldSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.workspace_premium_rounded,
                            size: 14,
                            color: AppColors.proGold,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isPro ? 'PRO ACTIVE' : 'OPTIONAL PRO UPGRADE',
                            style: const TextStyle(
                              color: AppColors.proGold,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ],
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
                          : 'The app is free forever with OpenStreetMap and ads. Upgrade anytime for ad-free lookups and Google Maps precision.',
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
                'Free vs. Pro Comparison',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 10),
              _buildComparisonTable(),
              const SizedBox(height: 20),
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
                  ...products.map((product) {
                    final isYearly =
                        product.id.toLowerCase().contains('year');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isYearly
                                ? AppColors.proGold
                                : AppColors.borderGreen,
                            width: isYearly ? 1.5 : 1,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  product.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ),
                              if (isYearly)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.proGoldSoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'BEST VALUE',
                                    style: TextStyle(
                                      color: AppColors.proGold,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              product.description,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          trailing: FilledButton(
                            onPressed: () =>
                                subscriptionService.buySubscription(product),
                            child: Text(product.price),
                          ),
                        ),
                      ),
                    );
                  })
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

  Widget _buildComparisonTable() {
    const rows = <(String, String, String)>[
      ('GPS Locality & Address', 'Included', 'Included'),
      ('Map Data Source', 'OpenStreetMap', 'Google Maps'),
      ('Building / Campus Detection', 'Basic', 'High Precision'),
      ('Nearby Places Lookup', 'On-demand', 'Google Places'),
      ('Share & Google Maps Link', 'Included', 'Included'),
      ('Local Search History', 'Included', 'Included'),
      ('Advertisements', 'Banner Ads', 'Ad-Free'),
    ];

    return Card(
      key: const Key('free_vs_pro_table'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: AppColors.mintTint,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                const Expanded(
                  flex: 5,
                  child: Text(
                    'Feature',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.forestGreen,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Expanded(
                  flex: 3,
                  child: Text(
                    'Free',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.proGoldSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Pro',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.proGold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.borderGreen),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Text(
                      rows[i].$1,
                      style: const TextStyle(
                        color: AppColors.textDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      rows[i].$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      rows[i].$3,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.forestGreen,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
