import 'package:flutter/material.dart';

import 'package:mysun_app/data/models/accommodation_listing.dart';

/// Price steps for the budget slider, in UGX. Hostels are priced per
/// semester and rentals per month, so the top end covers both.
const _priceSteps = [
  0, 100000, 200000, 300000, 400000, 500000, 600000, 800000, //
  1000000, 1200000, 1500000, 2000000, 3000000,
];

const _distanceOptions = [0.5, 1.0, 2.0, 5.0];

/// Opens the filter sheet; returns the new filters, or null if dismissed.
Future<AccommodationFilters?> showAccommodationFilterSheet(
  BuildContext context,
  AccommodationFilters current,
) {
  return showModalBottomSheet<AccommodationFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _FilterSheet(initial: current),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final AccommodationFilters initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late AccommodationFilters _f = widget.initial;

  int _stepIndex(int? price, {required bool upper}) {
    if (price == null) return upper ? _priceSteps.length - 1 : 0;
    final i = _priceSteps.indexWhere((p) => p >= price);
    return i < 0 ? _priceSteps.length - 1 : i;
  }

  String _priceText(int index, {required bool upper}) {
    if (upper && index == _priceSteps.length - 1) {
      return 'UGX ${formatUgx(_priceSteps[index])}+';
    }
    return 'UGX ${formatUgx(_priceSteps[index])}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final low = _stepIndex(_f.minPrice, upper: false);
    final high = _stepIndex(_f.maxPrice, upper: true);
    final unit = switch (_f.type) {
      AccommodationType.hostel => ' per semester',
      AccommodationType.rental => ' per month',
      null => '',
    };

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(text,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
        );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text('Filters',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800)),
                ),
                TextButton(
                  onPressed: () => setState(() => _f = _f.cleared()),
                  child: const Text('Clear all'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                heading('Budget$unit'),
                Text(
                  '${_priceText(low, upper: false)} – '
                  '${_priceText(high, upper: true)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700),
                ),
                RangeSlider(
                  values: RangeValues(low.toDouble(), high.toDouble()),
                  min: 0,
                  max: (_priceSteps.length - 1).toDouble(),
                  divisions: _priceSteps.length - 1,
                  labels: RangeLabels(
                    _priceText(low, upper: false),
                    _priceText(high, upper: true),
                  ),
                  onChanged: (v) {
                    final lo = v.start.round();
                    final hi = v.end.round();
                    setState(() => _f = _f.copyWith(
                          minPrice: () => lo == 0 ? null : _priceSteps[lo],
                          maxPrice: () => hi == _priceSteps.length - 1
                              ? null
                              : _priceSteps[hi],
                        ));
                  },
                ),
                heading('Who can stay'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Anyone'),
                      selected: _f.gender == null,
                      onSelected: (_) =>
                          setState(() => _f = _f.copyWith(gender: () => null)),
                    ),
                    for (final g in [GenderPolicy.female, GenderPolicy.male])
                      ChoiceChip(
                        avatar: Icon(g.icon, size: 16),
                        label: Text(g == GenderPolicy.female
                            ? 'Female or mixed'
                            : 'Male or mixed'),
                        selected: _f.gender == g,
                        onSelected: (_) =>
                            setState(() => _f = _f.copyWith(gender: () => g)),
                      ),
                  ],
                ),
                heading('People per room'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Any'),
                      selected: _f.occupants == null,
                      onSelected: (_) => setState(
                          () => _f = _f.copyWith(occupants: () => null)),
                    ),
                    for (final n in [1, 2, 3, 4])
                      ChoiceChip(
                        label: Text(n == 1 ? 'Single' : '$n people'),
                        selected: _f.occupants == n,
                        onSelected: (_) => setState(
                            () => _f = _f.copyWith(occupants: () => n)),
                      ),
                  ],
                ),
                heading('Distance from campus'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Any'),
                      selected: _f.maxDistanceKm == null,
                      onSelected: (_) => setState(
                          () => _f = _f.copyWith(maxDistanceKm: () => null)),
                    ),
                    for (final d in _distanceOptions)
                      ChoiceChip(
                        label: Text(d < 1
                            ? 'Within ${(d * 1000).round()} m'
                            : 'Within ${d.toStringAsFixed(0)} km'),
                        selected: _f.maxDistanceKm == d,
                        onSelected: (_) => setState(
                            () => _f = _f.copyWith(maxDistanceKm: () => d)),
                      ),
                  ],
                ),
                heading('Amenities'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in Amenity.values)
                      FilterChip(
                        avatar: Icon(a.icon, size: 16),
                        label: Text(a.label),
                        selected: _f.amenities.contains(a),
                        onSelected: (on) => setState(() => _f = _f.copyWith(
                              amenities: on
                                  ? {..._f.amenities, a}
                                  : ({..._f.amenities}..remove(a)),
                            )),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Only places with rooms free'),
                  value: _f.availableOnly,
                  onChanged: (v) =>
                      setState(() => _f = _f.copyWith(availableOnly: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Only university-gazetted hostels'),
                  subtitle: const Text(
                      'Registered with and inspected by the university'),
                  value: _f.gazettedOnly,
                  onChanged: (v) =>
                      setState(() => _f = _f.copyWith(gazettedOnly: v)),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, _f),
                  child: const Text('Show results'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
