import 'package:flutter/material.dart';

enum AccommodationType {
  hostel,
  rental;

  String get label => this == AccommodationType.hostel ? 'Hostel' : 'Rental';

  /// Hostels are billed per semester; independent rentals per month.
  String get priceUnit => this == AccommodationType.hostel ? 'semester' : 'month';

  String get priceUnitShort => this == AccommodationType.hostel ? 'sem' : 'mo';

  static AccommodationType fromJson(String? value) =>
      value == 'rental' ? AccommodationType.rental : AccommodationType.hostel;

  String toJson() => this == AccommodationType.hostel ? 'hostel' : 'rental';
}

/// How rooms are made available.
enum RoomSharingType {
  shared,
  private,
  both;

  String get label => switch (this) {
        RoomSharingType.shared => 'Shared rooms',
        RoomSharingType.private => 'Private rooms',
        RoomSharingType.both => 'Shared & private',
      };

  static RoomSharingType fromJson(String? value) => switch (value) {
        'private' => RoomSharingType.private,
        'both' => RoomSharingType.both,
        _ => RoomSharingType.shared,
      };

  String toJson() => name;
}

/// Who the listing accepts. Most Soroti hostels are single-sex or have
/// separate wings, so students filter on this first.
enum GenderPolicy {
  mixed,
  female,
  male;

  String get label => switch (this) {
        GenderPolicy.mixed => 'Mixed',
        GenderPolicy.female => 'Female only',
        GenderPolicy.male => 'Male only',
      };

  IconData get icon => switch (this) {
        GenderPolicy.mixed => Icons.people_alt_outlined,
        GenderPolicy.female => Icons.female,
        GenderPolicy.male => Icons.male,
      };

  static GenderPolicy fromJson(String? value) => switch (value) {
        'female' => GenderPolicy.female,
        'male' => GenderPolicy.male,
        _ => GenderPolicy.mixed,
      };

  String toJson() => name;
}

/// What a photo shows, so the photo tour can group them like listing sites
/// do (outside, rooms, bathrooms...). Order here is the tour order.
enum PhotoLabel {
  exterior('exterior', 'Outside', Icons.home_work_outlined),
  room('room', 'Rooms', Icons.bed_outlined),
  bathroom('bathroom', 'Bathrooms', Icons.shower_outlined),
  kitchen('kitchen', 'Kitchen', Icons.kitchen_outlined),
  commonArea('common_area', 'Common areas', Icons.weekend_outlined),
  compound('compound', 'Compound', Icons.yard_outlined),
  other('other', 'Other', Icons.photo_outlined);

  const PhotoLabel(this.key, this.label, this.icon);
  final String key;
  final String label;
  final IconData icon;

  static PhotoLabel fromJson(String? value) =>
      values.firstWhere((l) => l.key == value, orElse: () => PhotoLabel.other);
}

/// Fixed amenity vocabulary — the backend rejects anything else, which keeps
/// filters meaningful and lets every amenity have an icon.
enum Amenity {
  wifi('wifi', 'Wi-Fi', Icons.wifi),
  water('water', 'Running water', Icons.water_drop_outlined),
  powerBackup('power_backup', 'Power backup', Icons.solar_power_outlined),
  security('security', 'Security guard', Icons.security_outlined),
  cctv('cctv', 'CCTV', Icons.videocam_outlined),
  fence('fence', 'Fenced compound', Icons.fence_outlined),
  parking('parking', 'Parking', Icons.local_parking_outlined),
  kitchen('kitchen', 'Kitchen', Icons.kitchen_outlined),
  selfContained('self_contained', 'Self-contained', Icons.bathtub_outlined),
  studyRoom('study_room', 'Study room', Icons.menu_book_outlined),
  laundry('laundry', 'Laundry area', Icons.local_laundry_service_outlined),
  furnished('furnished', 'Furnished', Icons.chair_outlined),
  meals('meals', 'Meals available', Icons.restaurant_outlined),
  shuttle('shuttle', 'Campus shuttle', Icons.airport_shuttle_outlined),
  tv('tv', 'TV room', Icons.tv_outlined);

  const Amenity(this.key, this.label, this.icon);
  final String key;
  final String label;
  final IconData icon;

  static Amenity? fromJson(String value) {
    for (final a in values) {
      if (a.key == value) return a;
    }
    return null;
  }
}

/// One kind of room in a listing, e.g. "Double room" for 2 people at
/// 450,000 per semester with 3 still free.
class RoomOption {
  const RoomOption({
    required this.label,
    required this.occupants,
    required this.price,
    this.available,
    this.selfContained = false,
  });

  final String label;
  final int occupants;
  final int price;

  /// Rooms of this kind still free; null when the publisher didn't say.
  final int? available;
  final bool selfContained;

  bool get isFull => available == 0;

  String get occupantsLabel =>
      occupants == 1 ? '1 person' : '$occupants per room';

  factory RoomOption.fromJson(Map<String, dynamic> json) => RoomOption(
        label: json['label'] as String? ?? 'Room',
        occupants: (json['occupants'] as num?)?.toInt() ?? 1,
        price: (json['price'] as num?)?.toInt() ?? 0,
        available: (json['available'] as num?)?.toInt(),
        selfContained: json['self_contained'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'occupants': occupants,
        'price': price,
        'available': available,
        'self_contained': selfContained,
      };
}

/// An accommodation listing (spec §6.4 `accommodation_listings`, extended
/// with a labelled photo tour, room types, amenities, rules and reviews —
/// backend migration 0007). Publisher-submitted — see [PublisherRepository].
class AccommodationListing {
  const AccommodationListing({
    required this.id,
    required this.name,
    required this.type,
    required this.location,
    required this.price,
    required this.isGazetted,
    required this.roomSharing,
    required this.contactPhone,
    this.imageUrls = const [],
    this.imageLabels = const [],
    this.description,
    this.publisherName,
    this.publisherId,
    this.isAvailable = true,
    this.amenities = const [],
    this.roomOptions = const [],
    this.genderPolicy = GenderPolicy.mixed,
    this.distanceKm,
    this.mapUrl,
    this.whatsappPhone,
    this.billsIncluded = false,
    this.deposit,
    this.houseRules,
    this.rating = 0,
    this.ratingCount = 0,
    this.updatedAt,
  });

  final String id;
  final String name;
  final AccommodationType type;
  final String location;

  /// Rent in UGX, billed per [AccommodationType.priceUnit] (semester for
  /// hostels, month for independent rentals). With [roomOptions] this is the
  /// cheapest option, which the backend works out.
  final int price;

  /// Whether the hostel is registered/approved by the university
  /// (gazetted) or an independent, non-gazetted facility.
  final bool isGazetted;
  final RoomSharingType roomSharing;
  final String contactPhone;

  /// The first photo is the cover.
  final List<String> imageUrls;

  /// Same length as [imageUrls]: what each photo shows.
  final List<PhotoLabel> imageLabels;
  final String? description;
  final String? publisherName;
  final String? publisherId;
  final bool isAvailable;
  final List<Amenity> amenities;
  final List<RoomOption> roomOptions;
  final GenderPolicy genderPolicy;
  final double? distanceKm;

  /// A Google Maps share link (or any maps URL) to the building.
  final String? mapUrl;
  final String? whatsappPhone;

  /// Whether water and electricity are included in the rent.
  final bool billsIncluded;
  final int? deposit;
  final String? houseRules;
  final double rating;
  final int ratingCount;
  final DateTime? updatedAt;

  PhotoLabel labelAt(int i) =>
      i < imageLabels.length ? imageLabels[i] : PhotoLabel.other;

  /// Room options still taking people (or not saying), cheapest first.
  int? get roomsLeft {
    final counts = roomOptions.map((r) => r.available).whereType<int>();
    if (counts.isEmpty) return null;
    return counts.fold<int>(0, (a, b) => a + b);
  }

  bool get hasPriceRange =>
      roomOptions.map((r) => r.price).toSet().length > 1;

  factory AccommodationListing.fromJson(Map<String, dynamic> json) {
    final urls = (json['image_urls'] as List<dynamic>? ?? const [])
        .map((e) => e as String)
        .toList();
    final labels = (json['image_labels'] as List<dynamic>? ?? const [])
        .map((e) => PhotoLabel.fromJson(e as String?))
        .toList();
    return AccommodationListing(
      id: json['id'] as String,
      name: json['name'] as String,
      type: AccommodationType.fromJson(json['type'] as String?),
      location: json['location'] as String,
      price: (json['price'] as num?)?.toInt() ?? 0,
      isGazetted: json['is_gazetted'] as bool? ?? false,
      roomSharing: RoomSharingType.fromJson(json['room_sharing'] as String?),
      contactPhone: json['contact_phone'] as String? ?? '',
      imageUrls: urls,
      imageLabels: [
        for (var i = 0; i < urls.length; i++)
          i < labels.length ? labels[i] : PhotoLabel.other,
      ],
      description: json['description'] as String?,
      publisherName: json['publisher_name'] as String?,
      publisherId: json['publisher_id'] as String?,
      isAvailable: json['is_available'] as bool? ?? true,
      amenities: (json['amenities'] as List<dynamic>? ?? const [])
          .map((e) => Amenity.fromJson(e as String))
          .whereType<Amenity>()
          .toList(),
      roomOptions: (json['room_options'] as List<dynamic>? ?? const [])
          .map((e) => RoomOption.fromJson(e as Map<String, dynamic>))
          .toList(),
      genderPolicy: GenderPolicy.fromJson(json['gender_policy'] as String?),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      mapUrl: json['map_url'] as String?,
      whatsappPhone: json['whatsapp_phone'] as String?,
      billsIncluded: json['bills_included'] as bool? ?? false,
      deposit: (json['deposit'] as num?)?.toInt(),
      houseRules: json['house_rules'] as String?,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse(json['updated_at'] as String),
    );
  }

  /// The fields a publisher sets — the body of create and edit requests.
  Map<String, dynamic> toWriteJson() => {
        'name': name,
        'type': type.toJson(),
        'location': location,
        'price': price,
        'room_sharing': roomSharing.toJson(),
        'contact_phone': contactPhone,
        'image_urls': imageUrls,
        'image_labels': [
          for (var i = 0; i < imageUrls.length; i++) labelAt(i).key,
        ],
        'description': description,
        'is_available': isAvailable,
        'amenities': amenities.map((a) => a.key).toList(),
        'room_options': roomOptions.map((r) => r.toJson()).toList(),
        'gender_policy': genderPolicy.toJson(),
        'distance_km': distanceKm,
        'map_url': mapUrl,
        'whatsapp_phone': whatsappPhone,
        'bills_included': billsIncluded,
        'deposit': deposit,
        'house_rules': houseRules,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        ...toWriteJson(),
        'is_gazetted': isGazetted,
        'publisher_name': publisherName,
        'publisher_id': publisherId,
        'rating': rating,
        'rating_count': ratingCount,
        'updated_at': updatedAt?.toIso8601String(),
      };

  AccommodationListing copyWith({
    String? id,
    bool? isAvailable,
    String? publisherName,
    String? publisherId,
    int? price,
    double? rating,
    int? ratingCount,
  }) =>
      AccommodationListing.fromJson({
        ...toJson(),
        'id': id ?? this.id,
        if (isAvailable != null) 'is_available': isAvailable,
        if (publisherName != null) 'publisher_name': publisherName,
        if (publisherId != null) 'publisher_id': publisherId,
        if (price != null) 'price': price,
        if (rating != null) 'rating': rating,
        if (ratingCount != null) 'rating_count': ratingCount,
      });
}

/// A student's review of a listing.
class AccommodationReview {
  const AccommodationReview({
    required this.userId,
    required this.stars,
    this.userName,
    this.comment,
    this.updatedAt,
  });

  final String userId;
  final String? userName;
  final int stars;
  final String? comment;
  final DateTime? updatedAt;

  factory AccommodationReview.fromJson(Map<String, dynamic> json) =>
      AccommodationReview(
        userId: json['user_id'] as String,
        userName: json['user_name'] as String?,
        stars: (json['stars'] as num).toInt(),
        comment: json['comment'] as String?,
        updatedAt: json['updated_at'] == null
            ? null
            : DateTime.tryParse(json['updated_at'] as String),
      );
}

enum ReportReason {
  scam('scam', 'Looks like a scam'),
  wrongInfo('wrong_info', 'Wrong price, photos or details'),
  unavailable('unavailable', 'No longer available'),
  inappropriate('inappropriate', 'Inappropriate content'),
  other('other', 'Something else');

  const ReportReason(this.key, this.label);
  final String key;
  final String label;
}

enum AccommodationSort {
  recommended('recommended', 'Recommended'),
  priceAsc('price_asc', 'Price: low to high'),
  priceDesc('price_desc', 'Price: high to low'),
  newest('newest', 'Newest'),
  rating('rating', 'Top rated'),
  distance('distance', 'Closest to campus');

  const AccommodationSort(this.key, this.label);
  final String key;
  final String label;
}

/// Everything the student can narrow the list by. Maps 1:1 onto the query
/// parameters of `GET /accommodation`.
class AccommodationFilters {
  const AccommodationFilters({
    this.type,
    this.gender,
    this.minPrice,
    this.maxPrice,
    this.occupants,
    this.amenities = const {},
    this.availableOnly = false,
    this.gazettedOnly = false,
    this.maxDistanceKm,
    this.sort = AccommodationSort.recommended,
  });

  final AccommodationType? type;
  final GenderPolicy? gender;
  final int? minPrice;
  final int? maxPrice;
  final int? occupants;
  final Set<Amenity> amenities;
  final bool availableOnly;
  final bool gazettedOnly;
  final double? maxDistanceKm;
  final AccommodationSort sort;

  /// Filters set in the sheet (type and sort live outside it).
  int get activeCount => [
        gender != null,
        minPrice != null || maxPrice != null,
        occupants != null,
        amenities.isNotEmpty,
        availableOnly,
        gazettedOnly,
        maxDistanceKm != null,
      ].where((x) => x).length;

  Map<String, dynamic> toQuery() => {
        if (type != null) 'type': type!.toJson(),
        if (gender != null) 'gender': gender!.toJson(),
        if (minPrice != null) 'min_price': minPrice,
        if (maxPrice != null) 'max_price': maxPrice,
        if (occupants != null) 'occupants': occupants,
        if (amenities.isNotEmpty)
          'amenities': amenities.map((a) => a.key).join(','),
        if (availableOnly) 'available_only': true,
        if (gazettedOnly) 'gazetted_only': true,
        if (maxDistanceKm != null) 'max_distance_km': maxDistanceKm,
        if (sort != AccommodationSort.recommended) 'sort': sort.key,
      };

  /// Keeps the type and sort but clears everything in the filter sheet.
  AccommodationFilters cleared() => AccommodationFilters(type: type, sort: sort);

  AccommodationFilters copyWith({
    AccommodationType? Function()? type,
    GenderPolicy? Function()? gender,
    int? Function()? minPrice,
    int? Function()? maxPrice,
    int? Function()? occupants,
    Set<Amenity>? amenities,
    bool? availableOnly,
    bool? gazettedOnly,
    double? Function()? maxDistanceKm,
    AccommodationSort? sort,
  }) =>
      AccommodationFilters(
        type: type != null ? type() : this.type,
        gender: gender != null ? gender() : this.gender,
        minPrice: minPrice != null ? minPrice() : this.minPrice,
        maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
        occupants: occupants != null ? occupants() : this.occupants,
        amenities: amenities ?? this.amenities,
        availableOnly: availableOnly ?? this.availableOnly,
        gazettedOnly: gazettedOnly ?? this.gazettedOnly,
        maxDistanceKm:
            maxDistanceKm != null ? maxDistanceKm() : this.maxDistanceKm,
        sort: sort ?? this.sort,
      );

  /// Same rules as the backend's `_matches`/`_sorted`, for the mock repo.
  List<AccommodationListing> apply(List<AccommodationListing> all) {
    final out = all.where((l) {
      if (type != null && l.type != type) return false;
      if (gender != null &&
          l.genderPolicy != gender &&
          l.genderPolicy != GenderPolicy.mixed) {
        return false;
      }
      var rooms = l.roomOptions
          .where((r) => occupants == null || r.occupants == occupants)
          .toList();
      if (occupants != null && rooms.isEmpty) return false;
      if (availableOnly && l.roomOptions.isNotEmpty) {
        rooms = rooms.where((r) => r.available == null || r.available! > 0).toList();
        if (rooms.isEmpty) return false;
      }
      final prices = rooms.isEmpty ? [l.price] : rooms.map((r) => r.price);
      if (!prices.any((p) =>
          (minPrice == null || p >= minPrice!) &&
          (maxPrice == null || p <= maxPrice!))) return false;
      if (!l.amenities.toSet().containsAll(amenities)) return false;
      if (availableOnly && !l.isAvailable) return false;
      if (gazettedOnly && !l.isGazetted) return false;
      if (maxDistanceKm != null &&
          (l.distanceKm == null || l.distanceKm! > maxDistanceKm!)) {
        return false;
      }
      return true;
    }).toList();

    int byBool(bool a, bool b) => (a ? 0 : 1) - (b ? 0 : 1);
    switch (sort) {
      case AccommodationSort.priceAsc:
        out.sort((a, b) => a.price.compareTo(b.price));
      case AccommodationSort.priceDesc:
        out.sort((a, b) => b.price.compareTo(a.price));
      case AccommodationSort.newest:
        break; // the mock list is already newest first
      case AccommodationSort.rating:
        out.sort((a, b) => b.rating.compareTo(a.rating));
      case AccommodationSort.distance:
        out.sort((a, b) => (a.distanceKm ?? double.infinity)
            .compareTo(b.distanceKm ?? double.infinity));
      case AccommodationSort.recommended:
        out.sort((a, b) {
          final avail = byBool(a.isAvailable, b.isAvailable);
          if (avail != 0) return avail;
          final gaz = byBool(a.isGazetted, b.isGazetted);
          if (gaz != 0) return gaz;
          return byBool(a.imageUrls.isNotEmpty, b.imageUrls.isNotEmpty);
        });
    }
    return out;
  }
}

/// "1,250,000" — thousands separators without `intl`'s NumberFormat.
String formatUgx(int amount) {
  final s = amount.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}
