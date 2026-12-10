/// Travel preferences collected across the conversation.
///
/// The server merges what the user says into these and returns the result;
/// the app stores them and sends them back with the next message.
class TripPreferences {
  const TripPreferences(this.values);

  const TripPreferences.empty() : values = const {};

  factory TripPreferences.fromJson(Map<String, dynamic>? json) =>
      TripPreferences(Map<String, dynamic>.unmodifiable(json ?? const {}));

  /// Raw values exactly as the server returned them.
  final Map<String, dynamic> values;

  String? get destination => values['destination'] as String?;
  int? get durationDays => (values['durationDays'] as num?)?.toInt();
  int? get travelers => (values['travelers'] as num?)?.toInt();
  String? get visitorType => values['visitorType'] as String?;
  num? get budget => values['budget'] as num?;
  String? get currency => values['currency'] as String?;
  String? get budgetScope => values['budgetScope'] as String?;
  String? get pace => values['pace'] as String?;
  bool? get limitWalking => values['limitWalking'] as bool?;
  List<String> get interests =>
      (values['interests'] as List?)?.cast<String>() ?? const [];

  bool get isEmpty => values.isEmpty;

  Map<String, dynamic> toJson() => Map<String, dynamic>.of(values);

  /// Short human-readable labels for the chips above the input.
  List<String> get labels {
    return [
      if (destination != null) _capitalize(destination!),
      if (durationDays != null)
        '$durationDays ${durationDays == 1 ? 'day' : 'days'}',
      if (travelers != null)
        '$travelers ${travelers == 1 ? 'traveler' : 'travelers'}',
      if (visitorType != null) _capitalize(visitorType!),
      if (budget != null)
        '${_formatNumber(budget!)} ${currency ?? ''}'
                '${budgetScope == 'per_person'
                    ? ' / person'
                    : budgetScope == 'group'
                    ? ' total'
                    : ''}'
            .trim(),
      if (pace != null) '${_capitalize(pace!)} pace',
      if (limitWalking == true) 'Less walking',
      ...interests,
    ];
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

String _formatNumber(num value) {
  final whole = value.round();
  final digits = whole.abs().toString();
  final buffer = StringBuffer(whole < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Thousands separators without pulling in `intl`.
String formatAmount(num value) => _formatNumber(value);

/// Labels for the fields the assistant still needs (`missingFields`).
const Map<String, String> missingFieldLabels = {
  'destination': 'City',
  'durationDays': 'Number of days',
  'travelers': 'Travelers',
  'visitorType': 'Foreigner or Egyptian',
  'budget': 'Budget',
  'currency': 'Currency',
  'budgetScope': 'Per person or group',
};
