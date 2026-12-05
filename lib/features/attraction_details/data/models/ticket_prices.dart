/// One priced ticket, e.g. "Adult · EGP 550".
class TicketTier {
  const TicketTier({required this.label, required this.price});

  factory TicketTier.fromJson(Map<String, dynamic> json) => TicketTier(
    label: json['label'] as String,
    price: (json['price'] as num).toDouble(),
  );

  final String label;
  final double price;
}

/// Tiers for one audience, e.g. "Foreigners": Adult, Student.
class TicketGroup {
  const TicketGroup({required this.title, required this.tiers});

  factory TicketGroup.fromJson(Map<String, dynamic> json) => TicketGroup(
    title: json['title'] as String,
    tiers: _list(json['tiers'], TicketTier.fromJson),
  );

  final String title;
  final List<TicketTier> tiers;
}

/// Curated entry prices for one attraction (`assets/data/ticket_prices.json`).
class TicketPrices {
  const TicketPrices({
    this.currency = 'EGP',
    this.groups = const [],
    this.extras = const [],
    this.notes = const [],
    this.isFree = false,
    this.lastVerified,
    this.source,
  });

  factory TicketPrices.fromJson(Map<String, dynamic> json) => TicketPrices(
    currency: json['currency'] as String? ?? 'EGP',
    groups: _list(json['groups'], TicketGroup.fromJson),
    extras: _list(json['extras'], TicketTier.fromJson),
    notes: [for (final note in json['notes'] as List? ?? const []) '$note'],
    isFree: json['free'] as bool? ?? false,
    lastVerified: _month(json['lastVerified'] as String?),
    source: json['source'] as String?,
  );

  final String currency;
  final List<TicketGroup> groups;

  /// Optional add-ons (audio guide, inner tombs…).
  final List<TicketTier> extras;
  final List<String> notes;
  final bool isFree;

  /// Month the prices were last checked against [source].
  final DateTime? lastVerified;

  /// Official page the prices come from.
  final String? source;

  /// `YYYY-MM` → first day of that month.
  static DateTime? _month(String? value) {
    final parts = value?.split('-');
    if (parts == null || parts.length != 2) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) return null;
    return DateTime(year, month);
  }
}

List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) parse) => [
  for (final item in raw as List? ?? const [])
    parse(item as Map<String, dynamic>),
];
