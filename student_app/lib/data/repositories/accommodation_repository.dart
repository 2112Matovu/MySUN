import 'package:dio/dio.dart';

import 'package:mysun_app/core/constants/app_constants.dart';
import 'package:mysun_app/core/network/api_exception.dart';
import 'package:mysun_app/data/models/accommodation_listing.dart';

/// Maps onto `/api/v1/accommodation` (backend/app/api/v1/accommodation.py).
abstract interface class AccommodationRepository {
  Future<List<AccommodationListing>> list({
    AccommodationFilters filters = const AccommodationFilters(),
  });

  Future<AccommodationListing> getById(String id);

  Future<AccommodationListing> create(AccommodationListing listing);

  /// The owner editing their listing (including marking it full). Sends
  /// every publisher-set field; the backend keeps ownership and ratings.
  Future<AccommodationListing> update(AccommodationListing listing);

  Future<AccommodationListing> setAvailable(String id, bool available);

  /// University staff only: verify gazetted status after checking registration.
  Future<AccommodationListing> setGazettedAdmin(String id, bool gazetted);

  /// Publisher self-removal; admins remove through moderation (§5.1).
  Future<void> delete(String id);

  Future<List<AccommodationReview>> reviews(String id);

  /// Returns the listing's new (rating, ratingCount).
  Future<(double, int)> review(String id, {required int stars, String? comment});

  Future<void> report(String id, {required ReportReason reason, String? details});
}

class MockAccommodationRepository implements AccommodationRepository {
  static final List<AccommodationListing> _listings = [
    const AccommodationListing(
      id: 'acc-001',
      name: 'Green Valley Hostel',
      type: AccommodationType.hostel,
      location: '5 min walk from Main Gate',
      price: 650000,
      isGazetted: true,
      roomSharing: RoomSharingType.both,
      contactPhone: '+256 700 111 222',
      whatsappPhone: '+256 700 111 222',
      imageUrls: [
        'https://picsum.photos/seed/mysun-hostel-1/800/500',
        'https://picsum.photos/seed/mysun-hostel-1b/800/500',
        'https://picsum.photos/seed/mysun-hostel-1c/800/500',
        'https://picsum.photos/seed/mysun-hostel-1d/800/500',
        'https://picsum.photos/seed/mysun-hostel-1e/800/500',
      ],
      imageLabels: [
        PhotoLabel.exterior,
        PhotoLabel.room,
        PhotoLabel.room,
        PhotoLabel.bathroom,
        PhotoLabel.commonArea,
      ],
      description:
          'University-registered hostel with 24/7 security, water and power '
          'backup. Both shared (2-in-a-room) and private single rooms '
          'available.',
      publisherName: 'Green Valley Estates',
      publisherId: 'usr-010',
      amenities: [
        Amenity.wifi,
        Amenity.water,
        Amenity.powerBackup,
        Amenity.security,
        Amenity.fence,
        Amenity.studyRoom,
      ],
      roomOptions: [
        RoomOption(label: 'Single room', occupants: 1, price: 1200000, available: 2),
        RoomOption(label: 'Double room', occupants: 2, price: 650000, available: 5),
      ],
      genderPolicy: GenderPolicy.mixed,
      distanceKm: 0.4,
      mapUrl: 'https://maps.google.com/?q=1.7146,33.6111',
      billsIncluded: true,
      deposit: 100000,
      houseRules: 'Gate closes at 11 pm.\nNo visitors in rooms after 9 pm.',
      rating: 4.5,
      ratingCount: 12,
    ),
    const AccommodationListing(
      id: 'acc-002',
      name: 'Teso Students Lodge',
      type: AccommodationType.hostel,
      location: 'Arapai Road, 10 min from campus',
      price: 450000,
      isGazetted: true,
      roomSharing: RoomSharingType.shared,
      contactPhone: '+256 772 333 444',
      imageUrls: [
        'https://picsum.photos/seed/mysun-hostel-2/800/500',
        'https://picsum.photos/seed/mysun-hostel-2b/800/500',
      ],
      imageLabels: [PhotoLabel.exterior, PhotoLabel.kitchen],
      description:
          'Affordable shared rooms (3-in-a-room), communal kitchen and '
          'reading room. Registered with the Dean of Students office.',
      publisherName: 'Teso Students Lodge Management',
      amenities: [Amenity.water, Amenity.kitchen, Amenity.studyRoom],
      roomOptions: [
        RoomOption(label: 'Triple room', occupants: 3, price: 450000, available: 8),
      ],
      genderPolicy: GenderPolicy.female,
      distanceKm: 1.2,
      rating: 4.0,
      ratingCount: 5,
    ),
    const AccommodationListing(
      id: 'acc-003',
      name: 'Sunrise Self-Contained Rentals',
      type: AccommodationType.rental,
      location: 'Soroti Town, near Independence Square',
      price: 400000,
      isGazetted: false,
      roomSharing: RoomSharingType.private,
      contactPhone: '+256 753 555 666',
      imageUrls: [
        'https://picsum.photos/seed/mysun-rental-1/800/500',
        'https://picsum.photos/seed/mysun-rental-1b/800/500',
        'https://picsum.photos/seed/mysun-rental-1c/800/500',
      ],
      imageLabels: [PhotoLabel.exterior, PhotoLabel.room, PhotoLabel.bathroom],
      description:
          'Independent self-contained single rooms, not university-'
          'registered. Own kitchenette and bathroom. Ideal for finalists '
          'and staff.',
      publisherName: 'Sunrise Properties',
      amenities: [Amenity.selfContained, Amenity.water, Amenity.parking],
      genderPolicy: GenderPolicy.mixed,
      distanceKm: 3.5,
      deposit: 400000,
    ),
    const AccommodationListing(
      id: 'acc-004',
      name: 'Campus View Annex',
      type: AccommodationType.hostel,
      location: 'Directly opposite the Main Library',
      price: 750000,
      isGazetted: false,
      roomSharing: RoomSharingType.both,
      contactPhone: '+256 701 777 888',
      imageUrls: ['https://picsum.photos/seed/mysun-hostel-3/800/500'],
      imageLabels: [PhotoLabel.exterior],
      description:
          'Privately run annex, not yet gazetted by the university. Choice '
          'of 2-in-a-room sharing or private single rooms.',
      publisherName: 'Campus View Annex',
      isAvailable: false,
      genderPolicy: GenderPolicy.male,
      distanceKm: 0.1,
    ),
  ];

  static final Map<String, List<AccommodationReview>> _reviews = {
    'acc-001': [
      AccommodationReview(
        userId: 'usr-x',
        userName: 'Akello Grace',
        stars: 5,
        comment: 'Water never runs out and the guard is always at the gate.',
        updatedAt: DateTime(2026, 9, 12),
      ),
    ],
  };

  @override
  Future<List<AccommodationListing>> list({
    AccommodationFilters filters = const AccommodationFilters(),
  }) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    return filters.apply(_listings);
  }

  @override
  Future<AccommodationListing> getById(String id) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    return _listings.firstWhere(
      (l) => l.id == id,
      orElse: () => throw StateError('Accommodation listing $id not found'),
    );
  }

  int _cheapest(AccommodationListing l) => l.roomOptions.isEmpty
      ? l.price
      : l.roomOptions.map((r) => r.price).reduce((a, b) => a < b ? a : b);

  @override
  Future<AccommodationListing> create(AccommodationListing listing) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    final saved = listing.copyWith(
      id: 'acc-${DateTime.now().millisecondsSinceEpoch}',
      price: _cheapest(listing),
    );
    _listings.insert(0, saved);
    return saved;
  }

  @override
  Future<AccommodationListing> update(AccommodationListing listing) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    final i = _listings.indexWhere((l) => l.id == listing.id);
    if (i < 0) throw StateError('Accommodation listing ${listing.id} not found');
    final old = _listings[i];
    final saved = listing.copyWith(
      price: _cheapest(listing),
      publisherId: old.publisherId,
      publisherName: old.publisherName,
      rating: old.rating,
      ratingCount: old.ratingCount,
    );
    _listings[i] = saved;
    return saved;
  }

  @override
  Future<AccommodationListing> setAvailable(String id, bool available) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    final i = _listings.indexWhere((l) => l.id == id);
    _listings[i] = _listings[i].copyWith(isAvailable: available);
    return _listings[i];
  }

  @override
  Future<AccommodationListing> setGazettedAdmin(String id, bool gazetted) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    final i = _listings.indexWhere((l) => l.id == id);
    if (i < 0) throw StateError('Accommodation listing $id not found');
    _listings[i] = AccommodationListing.fromJson({
      ..._listings[i].toJson(), 'is_gazetted': gazetted,
    });
    return _listings[i];
  }

  @override
  Future<void> delete(String id) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    _listings.removeWhere((l) => l.id == id);
  }

  @override
  Future<List<AccommodationReview>> reviews(String id) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    return List.unmodifiable(_reviews[id] ?? const []);
  }

  @override
  Future<(double, int)> review(String id,
      {required int stars, String? comment}) async {
    await Future<void>.delayed(AppConstants.mockLatency);
    final list = _reviews.putIfAbsent(id, () => [])
      ..removeWhere((r) => r.userId == 'usr-me')
      ..insert(
        0,
        AccommodationReview(
          userId: 'usr-me',
          userName: 'You',
          stars: stars,
          comment: comment,
          updatedAt: DateTime.now(),
        ),
      );
    final avg = list.map((r) => r.stars).reduce((a, b) => a + b) / list.length;
    final rating = (avg * 10).round() / 10;
    final i = _listings.indexWhere((l) => l.id == id);
    if (i >= 0) {
      _listings[i] =
          _listings[i].copyWith(rating: rating, ratingCount: list.length);
    }
    return (rating, list.length);
  }

  @override
  Future<void> report(String id,
      {required ReportReason reason, String? details}) async {
    await Future<void>.delayed(AppConstants.mockLatency);
  }
}

class HttpAccommodationRepository implements AccommodationRepository {
  HttpAccommodationRepository(this._dio);
  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  AccommodationListing _parse(Response<dynamic> res) =>
      AccommodationListing.fromJson(res.data as Map<String, dynamic>);

  @override
  Future<List<AccommodationListing>> list({
    AccommodationFilters filters = const AccommodationFilters(),
  }) =>
      _guard(() async {
        final res =
            await _dio.get('/accommodation', queryParameters: filters.toQuery());
        return (res.data as List)
            .map((e) => AccommodationListing.fromJson(e as Map<String, dynamic>))
            .toList();
      });

  @override
  Future<AccommodationListing> getById(String id) =>
      _guard(() async => _parse(await _dio.get('/accommodation/$id')));

  @override
  Future<AccommodationListing> create(AccommodationListing listing) =>
      _guard(() async => _parse(
          await _dio.post('/accommodation', data: listing.toWriteJson())));

  @override
  Future<AccommodationListing> update(AccommodationListing listing) =>
      _guard(() async => _parse(await _dio.patch(
          '/accommodation/${listing.id}',
          data: listing.toWriteJson())));

  @override
  Future<AccommodationListing> setAvailable(String id, bool available) =>
      _guard(() async => _parse(await _dio
          .patch('/accommodation/$id', data: {'is_available': available})));

  @override
  Future<AccommodationListing> setGazettedAdmin(String id, bool gazetted) =>
      _guard(() async => _parse(await _dio.patch(
          '/admin/accommodation/$id/gazetted',
          data: {'is_verified': gazetted})));

  @override
  Future<void> delete(String id) =>
      _guard(() => _dio.delete('/accommodation/$id'));

  @override
  Future<List<AccommodationReview>> reviews(String id) => _guard(() async {
        final res = await _dio.get('/accommodation/$id/reviews');
        return (res.data as List)
            .map((e) => AccommodationReview.fromJson(e as Map<String, dynamic>))
            .toList();
      });

  @override
  Future<(double, int)> review(String id,
          {required int stars, String? comment}) =>
      _guard(() async {
        final res = await _dio.post('/accommodation/$id/reviews',
            data: {'stars': stars, 'comment': comment});
        final data = res.data as Map<String, dynamic>;
        return (
          (data['rating'] as num).toDouble(),
          (data['rating_count'] as num).toInt(),
        );
      });

  @override
  Future<void> report(String id,
          {required ReportReason reason, String? details}) =>
      _guard(() => _dio.post('/accommodation/$id/report',
          data: {'reason': reason.key, 'details': details}));
}
