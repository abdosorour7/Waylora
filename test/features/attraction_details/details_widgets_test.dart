import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/attraction_details/data/models/ticket_prices.dart';
import 'package:waylora/features/attraction_details/presentation/controllers/attraction_details_controller.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/details_location_card.dart';
import 'package:waylora/features/attraction_details/presentation/widgets/ticket_prices_card.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

const _attraction = AttractionModel(
  id: 'egyptian_museum',
  name: 'The Egyptian Museum',
  category: 'Museums',
  subtitleCategory: 'Museums & History',
  description: '',
  address: 'Tahrir Square, Cairo, Egypt',
  imageUrl: '',
  rating: 4.8,
  reviewCount: 10,
  latitude: 30,
  longitude: 31,
  distanceMeters: 100,
  isOpenNow: true,
  isIndoor: true,
);

const _prices = TicketPrices(
  groups: [
    TicketGroup(
      title: 'Foreigners',
      tiers: [
        TicketTier(label: 'Adult', price: 550),
        TicketTier(label: 'Student', price: 275),
      ],
    ),
  ],
  extras: [TicketTier(label: 'Inside the Great Pyramid', price: 1000)],
  notes: ['Children under 6 enter free.'],
  source: 'https://egymonuments.gov.eg',
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  TextDirection direction = TextDirection.ltr,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('DetailsLocationCard', () {
    testWidgets('hides contact rows when the place has none', (tester) async {
      await _pump(
        tester,
        DetailsLocationCard(attraction: _attraction, onCopyAddress: () {}),
      );

      expect(find.text('Phone'), findsNothing);
      expect(find.text('Website'), findsNothing);
    });

    testWidgets('shows phone and website, and taps reach the actions', (
      tester,
    ) async {
      var calls = 0;
      var opens = 0;
      await _pump(
        tester,
        DetailsLocationCard(
          attraction: _attraction,
          onCopyAddress: () {},
          phone: '+20 2 2579 6948',
          website: 'https://www.egymonuments.gov.eg/en/museums',
          onCall: () => calls++,
          onOpenWebsite: () => opens++,
        ),
      );

      expect(find.text('+20 2 2579 6948'), findsOneWidget);
      expect(find.text('egymonuments.gov.eg'), findsOneWidget);

      await tester.tap(find.text('+20 2 2579 6948'));
      await tester.tap(find.text('egymonuments.gov.eg'));
      expect(calls, 1);
      expect(opens, 1);
    });

    test('displayHost strips the scheme, path and www', () {
      expect(
        DetailsLocationCard.displayHost('https://www.example.com/a/b?c=1'),
        'example.com',
      );
      expect(DetailsLocationCard.displayHost('not a url'), 'not a url');
    });
  });

  group('right-to-left layout', () {
    testWidgets('location card mirrors without overflow', (tester) async {
      await _pump(
        tester,
        DetailsLocationCard(
          attraction: _attraction,
          onCopyAddress: () {},
          phone: '+20 2 2579 6948',
          website: 'https://egymonuments.gov.eg',
          onCall: () {},
          onOpenWebsite: () {},
        ),
        direction: TextDirection.rtl,
      );

      expect(tester.takeException(), isNull);
      // The copy button sits on the left edge in RTL.
      final copy = tester.getCenter(find.byTooltip('Copy address'));
      final address = tester.getCenter(find.text(_attraction.address));
      expect(copy.dx, lessThan(address.dx));
    });

    testWidgets('prices card mirrors without overflow', (tester) async {
      await _pump(
        tester,
        TicketPricesCard(
          isLoading: false,
          prices: _prices,
          hasEntryFee: null,
          onOpenSource: () {},
        ),
        direction: TextDirection.rtl,
      );

      expect(tester.takeException(), isNull);
      // Labels on the right, prices on the left.
      final label = tester.getCenter(find.text('Adult'));
      final price = tester.getCenter(find.text('EGP 550'));
      expect(price.dx, lessThan(label.dx));
      expect(find.text('EGP 1,000'), findsOneWidget);
    });
  });

  test('share text has the name, address and a maps link', () {
    final lines = AttractionDetailsController.shareText(_attraction)
        .split('\n');
    expect(lines, [
      'The Egyptian Museum',
      'Tahrir Square, Cairo, Egypt',
      'https://www.google.com/maps/search/?api=1&query=30.0%2C31.0',
    ]);
  });
}
