/// A server-validated itinerary (`tripDraft` in the API).
///
/// The parsed fields are read-only views; [toJson] returns the original map
/// so the draft goes back to the server exactly as it was received.
class TripPlan {
  TripPlan._(
    this._json, {
    required this.id,
    required this.version,
    required this.destination,
    required this.durationDays,
    required this.startDate,
    required this.travelers,
    required this.visitorType,
    required this.budget,
    required this.days,
    required this.costSummary,
    required this.assumptions,
    required this.sources,
    required this.places,
  });

  /// Throws [FormatException] when the map is not a trip plan.
  factory TripPlan.fromJson(Map<String, dynamic> json) {
    try {
      return TripPlan._(
        Map<String, dynamic>.unmodifiable(json),
        id: json['id'] as String,
        version: (json['version'] as num).toInt(),
        destination: json['destination'] as String,
        durationDays: (json['durationDays'] as num).toInt(),
        startDate: json['startDate'] as String?,
        travelers: (json['travelers'] as num).toInt(),
        visitorType: json['visitorType'] as String,
        budget: TripBudget.fromJson(json['budget'] as Map<String, dynamic>),
        days: [
          for (final d in json['days'] as List)
            TripDay.fromJson(d as Map<String, dynamic>),
        ],
        costSummary: CostSummary.fromJson(
          json['costSummary'] as Map<String, dynamic>,
        ),
        assumptions: (json['assumptions'] as List).cast<String>(),
        sources: [
          for (final s in json['sources'] as List)
            SourceRef.fromJson(s as Map<String, dynamic>),
        ],
        // Trips saved before the server sent places have none.
        places: [
          for (final p in json['places'] as List? ?? const [])
            TripPlace.fromJson(p as Map<String, dynamic>),
        ],
      );
    } on TypeError catch (e) {
      throw FormatException('Invalid trip plan: $e');
    }
  }

  final Map<String, dynamic> _json;
  final String id;
  final int version;
  final String destination;
  final int durationDays;
  final String? startDate;
  final int travelers;
  final String visitorType;
  final TripBudget budget;
  final List<TripDay> days;
  final CostSummary costSummary;
  final List<String> assumptions;
  final List<SourceRef> sources;

  /// Display data for each place, including map-database places the app's
  /// own list may not have.
  final List<TripPlace> places;

  Map<String, dynamic> toJson() => _json;

  /// Every place in visiting order.
  List<String> get placeIds => [
    for (final d in days)
      for (final a in d.activities) a.placeId,
  ];
}

class TripBudget {
  const TripBudget({
    required this.amount,
    required this.currency,
    required this.scope,
  });

  factory TripBudget.fromJson(Map<String, dynamic> json) => TripBudget(
    amount: json['amount'] as num,
    currency: json['currency'] as String,
    scope: json['scope'] as String,
  );

  final num amount;
  final String currency;
  final String scope;
}

class TripDay {
  const TripDay({
    required this.day,
    required this.activities,
    required this.transportCost,
  });

  factory TripDay.fromJson(Map<String, dynamic> json) => TripDay(
    day: (json['day'] as num).toInt(),
    activities: [
      for (final a in json['activities'] as List)
        TripActivity.fromJson(a as Map<String, dynamic>),
    ],
    transportCost: json['transportCost'] as num,
  );

  final int day;
  final List<TripActivity> activities;
  final num transportCost;
}

class TripActivity {
  const TripActivity({
    required this.placeId,
    required this.startTime,
    required this.durationMinutes,
    required this.travelMinutes,
    required this.travelMode,
    required this.distanceKm,
    required this.estimatedCost,
    required this.currency,
    required this.verificationStatus,
    this.note,
  });

  factory TripActivity.fromJson(Map<String, dynamic> json) => TripActivity(
    placeId: json['placeId'] as String,
    startTime: json['startTime'] as String,
    durationMinutes: (json['durationMinutes'] as num).toInt(),
    travelMinutes: (json['travelMinutes'] as num).toInt(),
    travelMode: json['travelMode'] as String?,
    distanceKm: json['distanceKm'] as num?,
    estimatedCost: json['estimatedCost'] as num?,
    currency: json['currency'] as String,
    verificationStatus: json['verificationStatus'] as String,
    note: json['note'] as String?,
  );

  final String placeId;
  final String startTime;
  final int durationMinutes;
  final int travelMinutes;
  final String? travelMode;
  final num? distanceKm;

  /// Tickets for the whole group; `null` means the price is unknown.
  final num? estimatedCost;
  final String currency;

  /// `verified`, `estimated` or `unknown`.
  final String verificationStatus;
  final String? note;

  String get endTime {
    final parts = startTime.split(':');
    final total =
        int.parse(parts[0]) * 60 + int.parse(parts[1]) + durationMinutes;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(total ~/ 60 % 24)}:${two(total % 60)}';
  }
}

class CostSummary {
  const CostSummary({
    required this.currency,
    required this.tickets,
    required this.transport,
    required this.knownTotal,
    required this.perPerson,
    required this.unknownCostPlaceIds,
    required this.budgetForGroup,
    required this.fitsBudget,
  });

  factory CostSummary.fromJson(Map<String, dynamic> json) => CostSummary(
    currency: json['currency'] as String,
    tickets: json['tickets'] as num,
    transport: json['transport'] as num,
    knownTotal: json['knownTotal'] as num,
    perPerson: json['perPerson'] as num,
    unknownCostPlaceIds: (json['unknownCostPlaceIds'] as List).cast<String>(),
    budgetForGroup: json['budgetForGroup'] as num?,
    fitsBudget: json['fitsBudget'] as bool?,
  );

  final String currency;
  final num tickets;
  final num transport;
  final num knownTotal;
  final num perPerson;
  final List<String> unknownCostPlaceIds;
  final num? budgetForGroup;

  /// `null` when unknown costs or a foreign-currency budget make it uncertain.
  final bool? fitsBudget;
}

class SourceRef {
  const SourceRef({required this.placeId, this.url});

  factory SourceRef.fromJson(Map<String, dynamic> json) => SourceRef(
    placeId: json['placeId'] as String,
    url: json['url'] as String?,
  );

  final String placeId;
  final String? url;

  Map<String, dynamic> toJson() => {'placeId': placeId, 'url': url};
}

/// One place of a trip as the server describes it (`places` in the API).
class TripPlace {
  const TripPlace({
    required this.placeId,
    required this.name,
    required this.nameAr,
    required this.lat,
    required this.lng,
    required this.category,
    this.externalId,
    this.externalSource,
  });

  factory TripPlace.fromJson(Map<String, dynamic> json) => TripPlace(
    placeId: json['placeId'] as String,
    name: json['name'] as String,
    nameAr: json['nameAr'] as String,
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
    category: json['category'] as String,
    externalId: json['externalId'] as String?,
    externalSource: json['externalSource'] as String?,
  );

  final String placeId;
  final String name;
  final String nameAr;
  final double lat;
  final double lng;
  final String category;

  /// Id in the map database (an OpenTripMap xid or a Geoapify place id) for
  /// places that are not in the curated list; their prices are unknown.
  final String? externalId;

  /// `opentripmap` or `geoapify`; null for curated places.
  final String? externalSource;
}
