import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mysun_app/data/models/accommodation_listing.dart';
import 'package:mysun_app/providers/accommodation_providers.dart';
import 'package:mysun_app/providers/auth_provider.dart';
import 'package:mysun_app/features/services/accommodation_filter_sheet.dart';
import 'package:mysun_app/features/services/campus_services_section.dart';
import 'package:mysun_app/features/transport/transport_screen.dart';
import 'package:mysun_app/widgets/accommodation_card.dart';
import 'package:mysun_app/widgets/state_views.dart';

enum _Service { transport, accommodation, campus }

/// §4.3 Services Hub — extensible services framework (§6). Transport and
/// Accommodation are both live; new services slot in the same way.
final _selectedServiceProvider =
    StateProvider<_Service>((ref) => _Service.transport);

class ServicesHubScreen extends ConsumerWidget {
  const ServicesHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(_selectedServiceProvider);
    final canPublish = ref.watch(currentUserProvider).role.canPublish;

    return Scaffold(
      appBar: AppBar(title: const Text('Services')),
      floatingActionButton: !canPublish
          ? null
          : switch (selected) {
              _Service.transport => FloatingActionButton.extended(
                  onPressed: () => context.push('/publish/new-transport'),
                  icon: const Icon(Icons.add_road_outlined),
                  label: const Text('Add Boda Rider'),
                ),
              _Service.accommodation => FloatingActionButton.extended(
                  onPressed: () => context.push('/publish/new-accommodation'),
                  icon: const Icon(Icons.add_home_outlined),
                  label: const Text('Add Listing'),
                ),
              _Service.campus => null,
            },
      body: Column(
        children: [
          SizedBox(
            height: 32 + 48 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.directions_bus_outlined, size: 18),
                  label: const Text('Transport'),
                  selected: selected == _Service.transport,
                  onSelected: (_) => ref
                      .read(_selectedServiceProvider.notifier)
                      .state = _Service.transport,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.home_outlined, size: 18),
                  label: const Text('Accommodation'),
                  selected: selected == _Service.accommodation,
                  onSelected: (_) => ref
                      .read(_selectedServiceProvider.notifier)
                      .state = _Service.accommodation,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.apartment_outlined, size: 18),
                  label: const Text('Campus services'),
                  selected: selected == _Service.campus,
                  onSelected: (_) => ref
                      .read(_selectedServiceProvider.notifier)
                      .state = _Service.campus,
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (selected) {
              _Service.transport => const TransportSection(),
              _Service.accommodation => const _AccommodationSection(),
              _Service.campus => const CampusServicesSection(),
            },
          ),
        ],
      ),
    );
  }
}

class _AccommodationSection extends ConsumerWidget {
  const _AccommodationSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(accommodationFiltersProvider);
    final listings = ref.watch(accommodationsProvider);
    final notifier = ref.read(accommodationFiltersProvider.notifier);
    final theme = Theme.of(context);
    final active = filters.activeCount;

    Widget typeChip(String label, AccommodationType? type) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: filters.type == type,
            onSelected: (_) =>
                notifier.state = filters.copyWith(type: () => type),
          ),
        );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(accommodationsProvider);
        await ref.read(accommodationsProvider.future);
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 32 + 48 * MediaQuery.textScalerOf(context).scale(1),
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Badge(
                      isLabelVisible: active > 0,
                      label: Text('$active'),
                      child: FilterChip(
                        avatar: const Icon(Icons.tune, size: 18),
                        label: const Text('Filters'),
                        selected: active > 0,
                        showCheckmark: false,
                        onSelected: (_) async {
                          final next =
                              await showAccommodationFilterSheet(context, filters);
                          if (next != null) notifier.state = next;
                        },
                      ),
                    ),
                  ),
                  typeChip('All', null),
                  typeChip('Hostels', AccommodationType.hostel),
                  typeChip('Rentals', AccommodationType.rental),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      listings.maybeWhen(
                        data: (items) => items.length == 1
                            ? '1 place'
                            : '${items.length} places',
                        orElse: () => '',
                      ),
                      style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  PopupMenuButton<AccommodationSort>(
                    tooltip: 'Sort',
                    initialValue: filters.sort,
                    onSelected: (s) => notifier.state = filters.copyWith(sort: s),
                    itemBuilder: (context) => [
                      for (final s in AccommodationSort.values)
                        PopupMenuItem(value: s, child: Text(s.label)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.sort, size: 18),
                          const SizedBox(width: 6),
                          Text(filters.sort.label,
                              style: theme.textTheme.labelLarge),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          listings.when(
            loading: () => const SliverFillRemaining(
              hasScrollBody: false,
              child: LoadingView(),
            ),
            error: (e, _) => SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorView(
                message: '$e',
                onRetry: () => ref.invalidate(accommodationsProvider),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                final filtered = active > 0 || filters.type != null;
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: filtered
                      ? EmptyState(
                          icon: Icons.filter_alt_off_outlined,
                          title: 'No places match',
                          message: 'Try a wider budget or fewer filters.',
                          action: OutlinedButton(
                            onPressed: () => notifier.state =
                                const AccommodationFilters(),
                            child: const Text('Clear filters'),
                          ),
                        )
                      : const EmptyState(
                          icon: Icons.home_outlined,
                          title: 'No listings yet',
                          message:
                              'Publishers can add hostels and rentals here.',
                        ),
                );
              }
              return SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, i) => AccommodationCard(
                  items[i],
                  onTap: () => context.push('/accommodation/${items[i].id}'),
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 88)),
        ],
      ),
    );
  }
}
