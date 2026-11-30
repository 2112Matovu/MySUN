import 'package:mysun_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

import 'package:mysun_app/data/models/accommodation_listing.dart';
import 'package:mysun_app/widgets/network_image_box.dart';

/// "UGX 450,000/sem", with "From" when room types are priced differently.
String accommodationPriceLabel(AccommodationListing l, {bool short = true}) {
  final unit = short ? l.type.priceUnitShort : l.type.priceUnit;
  final from = l.hasPriceRange ? 'From ' : '';
  return '${from}UGX ${formatUgx(l.price)}/$unit';
}

String distanceLabel(double km) => km < 1
    ? '${(km * 1000).round()} m from campus'
    : '${km.toStringAsFixed(km < 10 ? 1 : 0)} km from campus';

class AccommodationCard extends StatelessWidget {
  const AccommodationCard(this.listing, {super.key, this.onTap});

  final AccommodationListing listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final roomsLeft = listing.roomsLeft;
    final facts = [
      listing.genderPolicy.label,
      listing.roomSharing.label,
      if (listing.isAvailable && roomsLeft != null && roomsLeft > 0)
        '$roomsLeft ${roomsLeft == 1 ? 'room' : 'rooms'} left',
    ];

    return Card(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CoverGallery(listing: listing, onTap: onTap),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          listing.name,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (listing.ratingCount > 0) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.star_rounded,
                            size: 18, color: AppColors.brandSunDeep),
                        const SizedBox(width: 2),
                        Text(
                          '${listing.rating.toStringAsFixed(1)} '
                          '(${listing.ratingCount})',
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.place_outlined,
                          size: 15, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          listing.distanceKm == null
                              ? listing.location
                              : '${listing.location} · '
                                  '${distanceLabel(listing.distanceKm!)}',
                          style: muted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(facts.join(' · '),
                      style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (listing.amenities.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final a in listing.amenities.take(4))
                          _AmenityPill(a),
                        if (listing.amenities.length > 4)
                          _Pill(
                            child: Text('+${listing.amenities.length - 4}',
                                style: theme.textTheme.labelSmall),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          accommodationPriceLabel(listing),
                          style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary),
                        ),
                      ),
                      if (listing.billsIncluded)
                        Text('Bills included',
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Swipe through the first few photos right on the card, like listing apps
/// do, with the photo count and status badges over it.
class _CoverGallery extends StatefulWidget {
  const _CoverGallery({required this.listing, this.onTap});
  final AccommodationListing listing;
  final VoidCallback? onTap;

  @override
  State<_CoverGallery> createState() => _CoverGalleryState();
}

class _CoverGalleryState extends State<_CoverGallery> {
  static const _maxOnCard = 5;
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final urls = listing.imageUrls.take(_maxOnCard).toList();
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (urls.length < 2)
            NetworkImageBox(
              url: urls.isEmpty ? null : urls.first,
              category: 'Administration',
              aspectRatio: 16 / 10,
            )
          else
            PageView.builder(
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => GestureDetector(
                onTap: widget.onTap,
                child: NetworkImageBox(
                  url: urls[i],
                  category: 'Administration',
                  aspectRatio: 16 / 10,
                ),
              ),
            ),
          Positioned(
            top: 10,
            left: 10,
            child: Wrap(
              spacing: 6,
              children: [
                if (listing.isGazetted)
                  const _Badge(
                      text: 'Gazetted',
                      icon: Icons.verified,
                      color: AppColors.success),
                if (!listing.isAvailable)
                  const _Badge(text: 'Full', color: AppColors.danger),
              ],
            ),
          ),
          if (listing.imageUrls.length > 1)
            Positioned(
              bottom: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.imageScrim,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.photo_library_outlined,
                        size: 13, color: AppColors.onImage),
                    const SizedBox(width: 4),
                    Text('${listing.imageUrls.length}',
                        style: const TextStyle(
                            color: AppColors.onImage, fontSize: 11)),
                  ],
                ),
              ),
            ),
          if (urls.length > 1)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < urls.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: i == _page ? 8 : 6,
                        height: i == _page ? 8 : 6,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _page
                              ? AppColors.onImage
                              : AppColors.onImage.withValues(alpha: 0.55),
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
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: color,
      brightness: Theme.of(context).brightness,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: scheme.onPrimary),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
                color: scheme.onPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _AmenityPill extends StatelessWidget {
  const _AmenityPill(this.amenity);
  final Amenity amenity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Pill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(amenity.icon, size: 13, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(amenity.label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: child,
    );
  }
}
