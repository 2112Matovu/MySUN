import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mysun_app/core/theme/app_theme.dart';
import 'package:mysun_app/core/utils/phone_launcher.dart';
import 'package:mysun_app/data/models/accommodation_listing.dart';
import 'package:mysun_app/data/repositories/accommodation_repository.dart';
import 'package:mysun_app/data/repositories/auth_repository.dart';
import 'package:mysun_app/data/repositories/publisher_repository.dart';
import 'package:mysun_app/features/publishing/create_accommodation_screen.dart';
import 'package:mysun_app/features/services/accommodation_detail_screen.dart';
import 'package:mysun_app/features/services/accommodation_photos_screen.dart';
import 'package:mysun_app/providers/repositories.dart';
import 'package:mysun_app/providers/settings_provider.dart';
import 'package:mysun_app/widgets/accommodation_card.dart';

AccommodationListing _listing({
  List<RoomOption> rooms = const [],
  GenderPolicy gender = GenderPolicy.mixed,
  List<Amenity> amenities = const [],
  int price = 500000,
  double? distance,
  bool available = true,
  String id = 'x',
}) =>
    AccommodationListing(
      id: id,
      name: 'Hostel $id',
      type: AccommodationType.hostel,
      location: 'Main Gate',
      price: price,
      isGazetted: false,
      roomSharing: RoomSharingType.shared,
      contactPhone: '0700',
      roomOptions: rooms,
      genderPolicy: gender,
      amenities: amenities,
      distanceKm: distance,
      isAvailable: available,
    );

Future<void> _pumpScreen(WidgetTester tester, Widget screen,
    {double textScale = 1, Brightness brightness = Brightness.light}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(MockAuthRepository()),
      accommodationRepositoryProvider
          .overrideWithValue(MockAccommodationRepository()),
      publisherRepositoryProvider.overrideWithValue(MockPublisherRepository()),
    ],
    child: MaterialApp(
      theme: brightness == Brightness.light ? AppTheme.light() : AppTheme.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: screen,
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('model', () {
    test('fromJson gives every photo a label and skips unknown amenities', () {
      final l = AccommodationListing.fromJson({
        'id': 'a',
        'name': 'A',
        'type': 'hostel',
        'location': 'L',
        'price': 1,
        'contact_phone': '0',
        'image_urls': ['u1', 'u2', 'u3'],
        'image_labels': ['bathroom'],
        'amenities': ['wifi', 'swimming_pool'],
        'room_options': [
          {'label': 'Single', 'occupants': 1, 'price': 900000, 'available': 0},
          {'label': 'Double', 'occupants': 2, 'price': 400000, 'available': 3},
        ],
        'distance_km': 1,
        'rating': 4,
      });
      expect(l.imageLabels,
          [PhotoLabel.bathroom, PhotoLabel.other, PhotoLabel.other]);
      expect(l.amenities, [Amenity.wifi]);
      expect(l.roomsLeft, 3);
      expect(l.roomOptions.first.isFull, isTrue);
      expect(l.hasPriceRange, isTrue);
      expect(l.distanceKm, 1.0);
      expect(l.rating, 4.0);
      expect(l.toWriteJson()['image_labels'], ['bathroom', 'other', 'other']);
    });

    test('filters match the backend rules', () {
      final all = [
        _listing(
          id: 'a',
          gender: GenderPolicy.female,
          amenities: [Amenity.wifi, Amenity.water],
          distance: 0.5,
          rooms: const [
            RoomOption(label: 'Single', occupants: 1, price: 900000),
            RoomOption(label: 'Double', occupants: 2, price: 400000),
          ],
          price: 400000,
        ),
        _listing(id: 'b', gender: GenderPolicy.male, price: 300000),
        _listing(id: 'c', price: 700000, available: false, distance: 1),
      ];
      List<String> ids(AccommodationFilters f) =>
          f.apply(all).map((l) => l.id).toList();

      expect(ids(const AccommodationFilters(gender: GenderPolicy.female)),
          ['a', 'c']);
      expect(
          ids(const AccommodationFilters(occupants: 1, maxPrice: 500000)), []);
      expect(ids(const AccommodationFilters(maxPrice: 350000)), ['b']);
      expect(ids(const AccommodationFilters(minPrice: 500000, maxPrice: 800000)), ['c']);
      expect(ids(const AccommodationFilters(occupants: 2, availableOnly: true)),
          ['a']);
      expect(ids(const AccommodationFilters(amenities: {Amenity.water})), ['a']);
      expect(ids(const AccommodationFilters(availableOnly: true)), ['a', 'b']);
      expect(ids(const AccommodationFilters(maxDistanceKm: 1)), ['a', 'c']);
      expect(
          ids(const AccommodationFilters(sort: AccommodationSort.priceAsc)),
          ['b', 'a', 'c']);
      expect(
          const AccommodationFilters(
                  gender: GenderPolicy.male, amenities: {Amenity.wifi})
              .activeCount,
          2);
      expect(
          const AccommodationFilters(
                  minPrice: 1, type: AccommodationType.rental)
              .toQuery(),
          {'type': 'rental', 'min_price': 1});
    });

    test('WhatsApp numbers are made international', () {
      expect(internationalDigits('0772 123 456'), '256772123456');
      expect(internationalDigits('+256 772 123456'), '256772123456');
      expect(internationalDigits('00256772123456'), '256772123456');
    });
  });

  group('screens', () {
    for (final brightness in Brightness.values) {
      testWidgets('detail screen lays out at 360dp, 2x text, $brightness',
          (tester) async {
        _phoneSize(tester);
        await _pumpScreen(
            tester, const AccommodationDetailScreen(id: 'acc-001'),
            textScale: 2, brightness: brightness);
        expect(tester.takeException(), isNull);
        expect(find.text('Green Valley Hostel'), findsOneWidget);
        expect(find.text('Call'), findsOneWidget);
        expect(find.byTooltip('Chat on WhatsApp'), findsOneWidget);
      });
    }

    testWidgets('detail screen shows rooms, amenities and reviews',
        (tester) async {
      await _pumpScreen(tester, const AccommodationDetailScreen(id: 'acc-001'));
      final scrollable = find.byType(Scrollable).first;
      for (final text in [
        'Rooms and prices',
        'Single room',
        'What this place offers',
        'House rules',
        'Gate closes at 11 pm.',
        'Open in Maps',
        'Akello Grace',
      ]) {
        await tester.scrollUntilVisible(find.text(text), 200,
            scrollable: scrollable);
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('tapping the cover opens the full-screen viewer',
        (tester) async {
      await _pumpScreen(tester, const AccommodationDetailScreen(id: 'acc-001'));
      await tester.tap(find.bySemanticsLabel(RegExp('Photo 1 of 5')));
      await tester.pumpAndSettle();
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.text('Outside'), findsOneWidget);
      await tester.tap(find.byTooltip('Next photo'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 5'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Green Valley Hostel'), findsOneWidget);
    });

    testWidgets('photo tour groups photos by what they show', (tester) async {
      final listing =
          await MockAccommodationRepository().getById('acc-001');
      await _pumpScreen(
          tester, AccommodationPhotosScreen(listing: listing));
      expect(find.text('5 photos'), findsOneWidget);
      expect(find.text('Rooms (2)'), findsOneWidget);
      expect(find.text('Bathrooms (1)'), findsOneWidget);
    });

    for (final brightness in Brightness.values) {
      testWidgets('card lays out at 360dp, 2x text, $brightness',
          (tester) async {
        _phoneSize(tester);
        final listing =
            await MockAccommodationRepository().getById('acc-001');
        await tester.pumpWidget(MaterialApp(
          theme: brightness == Brightness.light
              ? AppTheme.light()
              : AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
              body: SingleChildScrollView(child: AccommodationCard(listing))),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('From UGX 650,000/sem'), findsOneWidget);
      });
    }

    testWidgets('publisher can add a room type to a new listing',
        (tester) async {
      _phoneSize(tester);
      await _pumpScreen(tester, const CreateAccommodationScreen(),
          textScale: 1.3);
      expect(tester.takeException(), isNull);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Add a room type'), 200,
          scrollable: scrollable);
      await tester.tap(find.text('Add a room type'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '2'));
      await tester.pump();
      expect(find.text('Double room'), findsOneWidget);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Price per semester (UGX) *'),
          '450000');
      await tester.tap(find.text('Save room type'));
      await tester.pumpAndSettle();
      expect(find.text('Double room'), findsOneWidget);
      expect(find.textContaining('UGX 450,000/sem'), findsOneWidget);
    });
  });
}
