import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/attraction_details/data/datasources/ticket_prices_local_datasource.dart';
import 'package:waylora/features/attraction_details/data/models/place_details.dart';

void main() {
  // The real bundled file, so a malformed edit to it fails the build.
  final dataSource = TicketPricesLocalDataSource(
    load: () => File(TicketPricesLocalDataSource.assetPath).readAsString(),
  );

  group('TicketPricesLocalDataSource', () {
    test('finds sample places by id', () async {
      final prices = await dataSource.find(id: 'egyptian_museum', name: '');
      expect(prices, isNotNull);
      expect(prices!.currency, 'EGP');
      expect(prices.groups.map((g) => g.title), ['Foreigners', 'Egyptians']);
      expect(prices.groups.first.tiers.first.price, 550);
      expect(prices.lastVerified, DateTime(2026, 12));
      expect(prices.source, startsWith('https://egymonuments.gov.eg/'));
    });

    test('finds API places by name through aliases', () async {
      final prices = await dataSource.find(
        id: '51a8c1…geoapify-hash',
        name: 'The Pyramids of Giza',
      );
      expect(prices?.groups.first.tiers.first.price, 700);
    });

    test('marks free places', () async {
      final prices = await dataSource.find(
        id: 'unknown',
        name: 'Khan El-Khalili Bazaar',
      );
      expect(prices?.isFree, isTrue);
    });

    test('returns null for places that are not curated', () async {
      expect(await dataSource.find(id: 'x', name: 'Al-Azhar Park'), isNull);
    });

    test('does not cache a failed load', () async {
      var calls = 0;
      final flaky = TicketPricesLocalDataSource(
        load: () async {
          if (calls++ == 0) throw const FileSystemException('missing');
          return '{"places": {"a": {"free": true}}}';
        },
      );
      await expectLater(flaky.find(id: 'a', name: ''), throwsException);
      expect((await flaky.find(id: 'a', name: ''))?.isFree, isTrue);
    });
  });

  test('normalizeName strips case, punctuation and a leading "the"', () {
    expect(
      TicketPricesLocalDataSource.normalizeName('The Egyptian  Museum!'),
      'egyptian museum',
    );
  });

  test('PlaceDetails reads the OSM fee tag', () {
    expect(PlaceDetails(fee: 'no').hasEntryFee, isFalse);
    expect(PlaceDetails(fee: 'yes').hasEntryFee, isTrue);
    expect(PlaceDetails().hasEntryFee, isNull);
  });
}
