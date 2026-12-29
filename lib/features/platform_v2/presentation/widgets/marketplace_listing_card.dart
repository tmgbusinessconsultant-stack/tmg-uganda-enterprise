import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_service.dart';
import '../p3_marketplace_growth_tab.dart';

class MarketplaceListingCard extends StatelessWidget {
  final PublicMarketplaceListing item;
  final bool isSaved;
  final Widget thumbnail;
  final VoidCallback onOpenStorefront;
  final VoidCallback onToggleSaved;
  final VoidCallback onAddToRfq;
  final VoidCallback onOrderWhatsApp;
  final VoidCallback onShareLink;
  final VoidCallback? onOpenWebsite;

  const MarketplaceListingCard({
    super.key,
    required this.item,
    required this.isSaved,
    required this.thumbnail,
    required this.onOpenStorefront,
    required this.onToggleSaved,
    required this.onAddToRfq,
    required this.onOrderWhatsApp,
    required this.onShareLink,
    this.onOpenWebsite,
  });

  bool get _isServiceListing {
    final s = item.sectorType.trim().toLowerCase();
    final u = item.unitLabel.trim().toLowerCase();
    return const {
          'services',
          'clinic',
          'hospitality',
          'salon',
          'consultancy',
          'logistics',
          'education',
          'repair',
        }.contains(s) ||
        u == 'session' ||
        u == 'service' ||
        u == 'visit' ||
        u == 'booking';
  }

  @override
  Widget build(BuildContext context) {
    final primaryCtaLabel = _isServiceListing
        ? 'Request Quote'
        : '+ Add to RFQ';
    final primaryCtaIcon = _isServiceListing
        ? Icons.request_quote_rounded
        : Icons.add_shopping_cart_rounded;

    return Container(
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: TmgColors.primaryNavy.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: TmgColors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onOpenStorefront,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    thumbnail,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  item.productName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: TmgColors.textDark,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  isSaved
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 20,
                                  color: isSaved
                                      ? TmgColors.statusRed
                                      : TmgColors.textMuted,
                                ),
                                tooltip: isSaved
                                    ? 'Remove from Saved'
                                    : 'Save Item',
                                onPressed: onToggleSaved,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${CurrencyService.format(item.price, item.currency)} / ${item.unitLabel}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: item.isAvailable
                                      ? TmgColors.statusGreen.withValues(
                                          alpha: 0.1,
                                        )
                                      : TmgColors.statusRed.withValues(
                                          alpha: 0.1,
                                        ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.isAvailable
                                      ? 'In Stock'
                                      : 'Out of Stock',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: item.isAvailable
                                        ? TmgColors.statusGreen
                                        : TmgColors.statusRed,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.businessName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: TmgColors.textDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (item.isVerifiedSeller) ...[
                                const SizedBox(width: 4),
                                const Tooltip(
                                  message: 'Verified TMG Seller',
                                  child: Icon(
                                    Icons.verified_rounded,
                                    size: 16,
                                    color: TmgColors.statusGreen,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (item.locationText.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 13,
                                  color: TmgColors.textMuted,
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    item.locationText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: TmgColors.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (item.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: TmgColors.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: TmgColors.primaryNavy.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${item.sectorLabel} • ${item.category}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        foregroundColor: TmgColors.onBrand,
                        elevation: 0,
                        minimumSize: const Size(44, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: onAddToRfq,
                      icon: Icon(primaryCtaIcon, size: 16),
                      label: Text(
                        primaryCtaLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                        foregroundColor: TmgColors.onBrand,
                        elevation: 0,
                        minimumSize: const Size(44, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: onOrderWhatsApp,
                      icon: const Icon(Icons.chat_rounded, size: 16),
                      label: const Text(
                        'WhatsApp',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TmgColors.primaryNavy,
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        minimumSize: const Size(44, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: onShareLink,
                      icon: const Icon(Icons.share_outlined, size: 16),
                      label: const Text(
                        'Share',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (onOpenWebsite != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: TmgColors.primaryNavy,
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          minimumSize: const Size(44, 38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: onOpenWebsite,
                        icon: const Icon(Icons.language_rounded, size: 16),
                        label: const Text(
                          'Website',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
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
}
