import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mysun_app/data/models/accommodation_listing.dart';
import 'package:mysun_app/providers/repositories.dart';

/// Type chip, filter sheet and sort menu of the Accommodation section.
final accommodationFiltersProvider = StateProvider<AccommodationFilters>(
  (ref) => const AccommodationFilters(),
);

final accommodationsProvider =
    FutureProvider.autoDispose<List<AccommodationListing>>((ref) async {
  final repo = ref.watch(accommodationRepositoryProvider);
  final filters = ref.watch(accommodationFiltersProvider);
  return repo.list(filters: filters);
});

final accommodationProvider =
    FutureProvider.autoDispose.family<AccommodationListing, String>(
        (ref, id) async {
  return ref.watch(accommodationRepositoryProvider).getById(id);
});

final accommodationReviewsProvider =
    FutureProvider.autoDispose.family<List<AccommodationReview>, String>(
        (ref, id) async {
  return ref.watch(accommodationRepositoryProvider).reviews(id);
});
