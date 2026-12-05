import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:waylora/features/attraction_details/data/models/ticket_prices.dart';

/// Reads curated prices from the bundled `assets/data/ticket_prices.json`.
///
/// No free places API returns ticket prices, so they are kept by hand from
/// official sources. Places match by id first (sample data), then by name
/// against each entry's `aliases` (Geoapify ids are opaque hashes).
class TicketPricesLocalDataSource {
  TicketPricesLocalDataSource({Future<String> Function()? load})
    : _load = load ?? (() => rootBundle.loadString(assetPath));

  static const String assetPath = 'assets/data/ticket_prices.json';

  final Future<String> Function() _load;

  Future<_PriceIndex>? _index;

  /// Prices for the place, or `null` when it is not in the curated list.
  Future<TicketPrices?> find({required String id, required String name}) async {
    final index = await (_index ??= _readIndex());
    return index.byId[id] ?? index.byName[normalizeName(name)];
  }

  Future<_PriceIndex> _readIndex() async {
    try {
      final json = jsonDecode(await _load()) as Map<String, dynamic>;
      final places = json['places'] as Map<String, dynamic>? ?? const {};

      final byId = <String, TicketPrices>{};
      final byName = <String, TicketPrices>{};
      for (final MapEntry(:key, :value) in places.entries) {
        final entry = value as Map<String, dynamic>;
        final prices = TicketPrices.fromJson(entry);
        byId[key] = prices;
        for (final alias in entry['aliases'] as List? ?? const []) {
          byName[normalizeName('$alias')] = prices;
        }
      }
      return _PriceIndex(byId, byName);
    } catch (_) {
      // Let a later call try again instead of caching the failure.
      _index = null;
      rethrow;
    }
  }

  /// "The Egyptian Museum!" → "egyptian museum".
  static String normalizeName(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9؀-ۿ]+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'^the '), '');
}

class _PriceIndex {
  const _PriceIndex(this.byId, this.byName);

  final Map<String, TicketPrices> byId;
  final Map<String, TicketPrices> byName;
}
