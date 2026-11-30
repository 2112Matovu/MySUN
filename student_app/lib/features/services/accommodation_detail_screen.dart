import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mysun_app/core/theme/app_colors.dart';
import 'package:mysun_app/core/utils/phone_launcher.dart';
import 'package:mysun_app/data/models/accommodation_listing.dart';
import 'package:mysun_app/features/services/accommodation_photos_screen.dart';
import 'package:mysun_app/providers/accommodation_providers.dart';
import 'package:mysun_app/providers/auth_provider.dart';
import 'package:mysun_app/providers/publisher_provider.dart';
import 'package:mysun_app/providers/repositories.dart';
import 'package:mysun_app/widgets/accommodation_card.dart';
import 'package:mysun_app/widgets/network_image_box.dart';
import 'package:mysun_app/widgets/photo_viewer.dart';
import 'package:mysun_app/widgets/state_views.dart';

class AccommodationDetailScreen extends ConsumerWidget {
  const AccommodationDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(accommodationProvider(id));
    return async.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Accommodation')),
        body: const LoadingView(),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Accommodation')),
        body: ErrorView(
          message: '$e',
          onRetry: () => ref.invalidate(accommodationProvider(id)),
        ),
      ),
      data: (listing) => _Body(listing),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body(this.listing);
  final AccommodationListing listing;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  final _reviewsKey = GlobalKey();
  int _page = 0;
  bool _busy = false;

  AccommodationListing get listing => widget.listing;

  List<String> get _captions => [
        for (var i = 0; i < listing.imageUrls.length; i++)
          listing.labelAt(i).label,
      ];

  void _openPhoto(int i) => openPhotoViewer(context,
      urls: listing.imageUrls, captions: _captions, initialIndex: i);

  void _refresh() {
    ref.invalidate(accommodationProvider(listing.id));
    ref.invalidate(accommodationsProvider);
  }

  Future<void> _setAvailable(bool available) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(accommodationRepositoryProvider)
          .setAvailable(listing.id, available);
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(available
              ? 'Listing marked as having rooms free'
              : 'Listing marked as full'),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setGazetted(bool gazetted) async {
    setState(() => _busy = true);
    try {
      await ref.read(accommodationRepositoryProvider)
          .setGazettedAdmin(listing.id, gazetted);
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(gazetted
              ? 'University registration confirmed'
              : 'University registration removed'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this listing?'),
        content: const Text(
            'Students will no longer see it. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(accommodationRepositoryProvider).delete(listing.id);
      ref.invalidate(accommodationsProvider);
      ref.invalidate(publisherSubmissionsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Listing removed')));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _writeReview() async {
    final result = await showModalBottomSheet<(double, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _ReviewSheet(listing: listing),
    );
    if (result == null || !mounted) return;
    ref.invalidate(accommodationReviewsProvider(listing.id));
    _refresh();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Thanks for your review')));
  }

  Future<void> _report() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _ReportSheet(listing: listing),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Report sent. The admins will look into it.')));
    }
  }

  void _openMap() {
    final url = listing.mapUrl;
    final uri = url != null && url.trim().isNotEmpty
        ? Uri.tryParse(url.trim())
        : Uri.https('www.google.com', '/maps/search/', {
            'api': '1',
            'query': '${listing.name}, ${listing.location}, Soroti',
          });
    if (uri == null) return;
    openExternalUrl(context, uri, failure: 'Could not open the map');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final user = ref.watch(currentUserProvider);
    final isOwner = auth.isLoggedIn &&
        listing.publisherId != null &&
        listing.publisherId == user.id;
    final muted = theme.textTheme.bodyMedium
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      bottomNavigationBar: _ContactBar(listing: listing),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 300,
            title: const Text('Accommodation'),
            actions: [
              if (auth.isLoggedIn && user.role.isAdminLevel)
                PopupMenuButton<bool>(
                  enabled: !_busy,
                  tooltip: 'University registration',
                  onSelected: _setGazetted,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: !listing.isGazetted,
                      child: Text(listing.isGazetted
                          ? 'Remove gazetted status'
                          : 'Confirm gazetted status'),
                    ),
                  ],
                ),
              if (isOwner)
                PopupMenuButton<String>(
                  enabled: !_busy,
                  tooltip: 'Manage listing',
                  onSelected: (v) => switch (v) {
                    'edit' => context.push('/publish/edit-accommodation',
                        extra: listing),
                    'full' => _setAvailable(false),
                    'free' => _setAvailable(true),
                    'remove' => _remove(),
                    _ => null,
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                        value: 'edit', child: Text('Edit listing')),
                    if (listing.isAvailable)
                      const PopupMenuItem(
                          value: 'full', child: Text('Mark as full'))
                    else
                      const PopupMenuItem(
                          value: 'free', child: Text('Mark rooms as free')),
                    const PopupMenuItem(
                        value: 'remove', child: Text('Remove listing')),
                  ],
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: _HeroGallery(
                listing: listing,
                page: _page,
                onPageChanged: (i) => setState(() => _page = i),
                onTap: _openPhoto,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  Text(listing.name,
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (listing.ratingCount > 0)
                        InkWell(
                          onTap: () {
                            final ctx = _reviewsKey.currentContext;
                            if (ctx != null) {
                              Scrollable.ensureVisible(ctx,
                                  duration: const Duration(milliseconds: 300));
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded,
                                  size: 18, color: AppColors.brandSunDeep),
                              const SizedBox(width: 2),
                              Text(
                                '${listing.rating.toStringAsFixed(1)} · '
                                '${listing.ratingCount} '
                                '${listing.ratingCount == 1 ? 'review' : 'reviews'}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                    decoration: TextDecoration.underline),
                              ),
                            ],
                          ),
                        )
                      else
                        Text('No reviews yet', style: muted),
                      Text('·', style: muted),
                      Text(listing.type.label, style: muted),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.place_outlined,
                          size: 18, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          listing.distanceKm == null
                              ? listing.location
                              : '${listing.location}\n'
                                  '${distanceLabel(listing.distanceKm!)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  if (!listing.isAvailable) ...[
                    const SizedBox(height: 16),
                    _Notice(
                      icon: Icons.event_busy_outlined,
                      color: theme.colorScheme.errorContainer,
                      onColor: theme.colorScheme.onErrorContainer,
                      text: 'Currently full. You can still contact them to '
                          'join a waiting list.',
                    ),
                  ],
                  const SizedBox(height: 20),
                  _Highlights(listing),
                  if (listing.imageUrls.length > 1) ...[
                    const _Divider(),
                    _SectionTitle(
                      'Photos',
                      trailing: TextButton(
                        onPressed: () =>
                            AccommodationPhotosScreen.open(context, listing),
                        child: Text('Show all ${listing.imageUrls.length}'),
                      ),
                    ),
                    _ThumbStrip(listing: listing, onTap: _openPhoto),
                  ],
                  const _Divider(),
                  const _SectionTitle('Rooms and prices'),
                  _Rooms(listing),
                  const SizedBox(height: 12),
                  _Costs(listing),
                  if (listing.amenities.isNotEmpty) ...[
                    const _Divider(),
                    const _SectionTitle('What this place offers'),
                    _Amenities(listing.amenities),
                  ],
                  if (listing.description != null &&
                      listing.description!.trim().isNotEmpty) ...[
                    const _Divider(),
                    const _SectionTitle('About this place'),
                    Text(listing.description!,
                        style:
                            theme.textTheme.bodyLarge?.copyWith(height: 1.55)),
                  ],
                  if (listing.houseRules != null &&
                      listing.houseRules!.trim().isNotEmpty) ...[
                    const _Divider(),
                    const _SectionTitle('House rules'),
                    for (final rule in listing.houseRules!
                        .split('\n')
                        .map((r) => r.trim())
                        .where((r) => r.isNotEmpty))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.rule,
                                size: 18, color: theme.colorScheme.primary),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text(rule,
                                    style: theme.textTheme.bodyMedium)),
                          ],
                        ),
                      ),
                  ],
                  const _Divider(),
                  const _SectionTitle('Location'),
                  Text(listing.location, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _openMap,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Open in Maps'),
                  ),
                  const _Divider(),
                  KeyedSubtree(
                    key: _reviewsKey,
                    child: _Reviews(
                      listing: listing,
                      canReview: auth.isLoggedIn && !isOwner,
                      onWrite: _writeReview,
                    ),
                  ),
                  const _Divider(),
                  _Notice(
                    icon: Icons.shield_outlined,
                    color: theme.colorScheme.secondaryContainer,
                    onColor: theme.colorScheme.onSecondaryContainer,
                    text: 'Stay safe: visit the room before paying anything, '
                        'pay the owner or hostel office directly, and get a '
                        'receipt. Never send money to a "broker" you have '
                        'not met.',
                  ),
                  const SizedBox(height: 16),
                  if (listing.publisherName != null)
                    Text('Listed by ${listing.publisherName}', style: muted),
                  if (listing.updatedAt != null) ...[
                    const SizedBox(height: 2),
                    Text('Updated ${_dateLabel(listing.updatedAt!)}',
                        style: muted),
                  ],
                  if (auth.isLoggedIn && !isOwner)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: theme.colorScheme.error),
                        onPressed: _report,
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: const Text('Report this listing'),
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

String _dateLabel(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final local = d.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}

class _HeroGallery extends StatelessWidget {
  const _HeroGallery({
    required this.listing,
    required this.page,
    required this.onPageChanged,
    required this.onTap,
  });

  final AccommodationListing listing;
  final int page;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final images = listing.imageUrls;
    if (images.isEmpty) {
      return const NetworkImageBox(
          url: null, category: 'Administration', height: 300);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: images.length,
          onPageChanged: onPageChanged,
          itemBuilder: (context, i) => GestureDetector(
            onTap: () => onTap(i),
            child: Semantics(
              button: true,
              label: 'Photo ${i + 1} of ${images.length}, open full screen',
              child: NetworkImageBox(
                  url: images[i], category: 'Administration', height: 300),
            ),
          ),
        ),
        // Keeps the app bar's back arrow readable over bright photos.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment(0, -0.3),
                colors: [AppColors.imageScrim, Colors.transparent],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.imageScrim,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${page + 1} / ${images.length} · ${listing.labelAt(page).label}',
                style: const TextStyle(
                    color: AppColors.onImage,
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ThumbStrip extends StatelessWidget {
  const _ThumbStrip({required this.listing, required this.onTap});
  final AccommodationListing listing;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: listing.imageUrls.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) => GestureDetector(
          onTap: () => onTap(i),
          child: SizedBox(
            width: 112,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NetworkImageBox(
                  url: listing.imageUrls[i],
                  category: 'Administration',
                  height: 78,
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(height: 4),
                Text(listing.labelAt(i).label,
                    style: theme.textTheme.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Highlights extends StatelessWidget {
  const _Highlights(this.listing);
  final AccommodationListing listing;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        listing.isGazetted ? Icons.verified_outlined : Icons.info_outline,
        listing.isGazetted ? 'Gazetted' : 'Not gazetted',
        listing.isGazetted
            ? 'Registered with the university'
            : 'Independent, not inspected by the university',
      ),
      (listing.genderPolicy.icon, listing.genderPolicy.label, 'Who can stay'),
      (Icons.bed_outlined, listing.roomSharing.label, 'Room sharing'),
      (
        listing.type == AccommodationType.hostel
            ? Icons.apartment_outlined
            : Icons.house_outlined,
        listing.type.label,
        'Billed per ${listing.type.priceUnit}',
      ),
    ];
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (icon, title, subtitle) in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text(subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Rooms extends StatelessWidget {
  const _Rooms(this.listing);
  final AccommodationListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = listing.type.priceUnit;
    final rooms = listing.roomOptions;
    if (rooms.isEmpty) {
      return Text(
        'UGX ${formatUgx(listing.price)} per $unit',
        style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800, color: theme.colorScheme.primary),
      );
    }
    return Column(
      children: [
        for (final r in rooms)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.label,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        [
                          r.occupantsLabel,
                          if (r.selfContained) 'Self-contained',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('UGX ${formatUgx(r.price)}',
                        style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary)),
                    Text('per $unit', style: theme.textTheme.labelSmall),
                    if (r.available != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        r.isFull
                            ? 'Full'
                            : '${r.available} ${r.available == 1 ? 'room' : 'rooms'} left',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: r.isFull
                              ? theme.colorScheme.error
                              : AppColors.success,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Costs extends StatelessWidget {
  const _Costs(this.listing);
  final AccommodationListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(IconData icon, String text, {Color? color}) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color ?? theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
            ],
          ),
        );
    return Column(
      children: [
        listing.billsIncluded
            ? row(Icons.bolt, 'Water and electricity included in the rent',
                color: AppColors.success)
            : row(Icons.bolt_outlined,
                'Water and electricity paid separately — ask how much'),
        if (listing.deposit != null && listing.deposit! > 0)
          row(Icons.savings_outlined,
              'Deposit / booking fee: UGX ${formatUgx(listing.deposit!)}'),
      ],
    );
  }
}

class _Amenities extends StatelessWidget {
  const _Amenities(this.amenities);
  final List<Amenity> amenities;

  static const _shown = 8;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget tile(Amenity a) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(a.icon, size: 22, color: theme.colorScheme.onSurface),
              const SizedBox(width: 14),
              Expanded(child: Text(a.label, style: theme.textTheme.bodyLarge)),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final a in amenities.take(_shown)) tile(a),
        if (amenities.length > _shown) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (context) => ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                children: [
                  Text('What this place offers',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final a in amenities) tile(a),
                ],
              ),
            ),
            child: Text('Show all ${amenities.length} amenities'),
          ),
        ],
      ],
    );
  }
}

class _Reviews extends ConsumerWidget {
  const _Reviews({
    required this.listing,
    required this.canReview,
    required this.onWrite,
  });

  final AccommodationListing listing;
  final bool canReview;
  final VoidCallback onWrite;

  static const _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(accommodationReviewsProvider(listing.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          listing.ratingCount == 0
              ? 'Reviews'
              : '★ ${listing.rating.toStringAsFixed(1)} · '
                  '${listing.ratingCount} '
                  '${listing.ratingCount == 1 ? 'review' : 'reviews'}',
        ),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          ),
          error: (e, _) => Text('Could not load reviews: $e',
              style: theme.textTheme.bodySmall),
          data: (reviews) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (reviews.isEmpty)
                Text(
                  'No reviews yet. If you have stayed here, help other '
                  'students by sharing what it is like.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant),
                ),
              for (final r in reviews.take(_shown)) _ReviewTile(r),
              if (reviews.length > _shown)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (context) => DraggableScrollableSheet(
                      expand: false,
                      initialChildSize: 0.8,
                      builder: (context, scroll) => ListView(
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        children: [for (final r in reviews) _ReviewTile(r)],
                      ),
                    ),
                  ),
                  child: Text('Show all ${reviews.length} reviews'),
                ),
            ],
          ),
        ),
        if (canReview) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onWrite,
            icon: const Icon(Icons.rate_review_outlined),
            label: const Text('Write a review'),
          ),
        ],
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile(this.review);
  final AccommodationReview review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = (review.userName?.trim().isNotEmpty ?? false)
        ? review.userName!.trim()
        : 'Student';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                child: Text(name[0].toUpperCase()),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Row(
                      children: [
                        for (var i = 1; i <= 5; i++)
                          Icon(
                            i <= review.stars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 14,
                            color: AppColors.brandSunDeep,
                          ),
                        if (review.updatedAt != null) ...[
                          const SizedBox(width: 6),
                          Text(_dateLabel(review.updatedAt!),
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(review.comment!, style: theme.textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet({required this.listing});
  final AccommodationListing listing;

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  final _comment = TextEditingController();
  int _stars = 0;
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final text = _comment.text.trim();
      final result = await ref.read(accommodationRepositoryProvider).review(
            widget.listing.id,
            stars: _stars,
            comment: text.isEmpty ? null : text,
          );
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Review ${widget.listing.name}',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Reviewing again replaces your earlier review.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i ${i == 1 ? 'star' : 'stars'}',
                  onPressed: () => setState(() => _stars = i),
                  icon: Icon(
                    i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 36,
                    color: AppColors.brandSunDeep,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            minLines: 3,
            maxLines: 6,
            maxLength: 600,
            decoration: const InputDecoration(
              labelText: 'What was it like? (optional)',
              hintText: 'Water, power, security, the landlord, noise...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _stars == 0 || _sending ? null : _send,
              child: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Post review'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.listing});
  final AccommodationListing listing;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _details = TextEditingController();
  ReportReason? _reason;
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final text = _details.text.trim();
      await ref.read(accommodationRepositoryProvider).report(
            widget.listing.id,
            reason: _reason!,
            details: text.isEmpty ? null : text,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Report this listing',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Only the admins see reports.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          RadioGroup<ReportReason>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v),
            child: Column(
              children: [
                for (final r in ReportReason.values)
                  RadioListTile<ReportReason>(
                    contentPadding: EdgeInsets.zero,
                    value: r,
                    title: Text(r.label),
                  ),
              ],
            ),
          ),
          TextField(
            controller: _details,
            minLines: 2,
            maxLines: 4,
            maxLength: 600,
            decoration: const InputDecoration(
              labelText: 'Details (optional)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _reason == null || _sending ? null : _send,
              child: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Send report'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Price on the left, WhatsApp and Call on the right — always in reach.
class _ContactBar extends StatelessWidget {
  const _ContactBar({required this.listing});
  final AccommodationListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final whatsapp = (listing.whatsappPhone?.trim().isNotEmpty ?? false)
        ? listing.whatsappPhone!.trim()
        : null;
    return Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      accommodationPriceLabel(listing),
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      listing.isAvailable ? 'Rooms available' : 'Currently full',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: listing.isAvailable
                            ? AppColors.success
                            : theme.colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (whatsapp != null) ...[
                IconButton.filledTonal(
                  tooltip: 'Chat on WhatsApp',
                  onPressed: () => openWhatsApp(
                    context,
                    whatsapp,
                    message: 'Hello, I saw ${listing.name} on MySun. '
                        'Are there rooms available?',
                  ),
                  icon: const Icon(Icons.chat_outlined),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton.icon(
                onPressed: () => callNumber(context, listing.contactPhone),
                icon: const Icon(Icons.call),
                label: const Text('Call'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    required this.color,
    required this.onColor,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: onColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: onColor)),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => const Divider(height: 40);
}
