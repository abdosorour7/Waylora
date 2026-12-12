import 'package:get/get.dart';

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
        (durationDays == 1 ? 'ai_days_one' : 'ai_days_many')
            .trParams({'n': '$durationDays'}),
      if (travelers != null)
        (travelers == 1 ? 'ai_traveler_one' : 'ai_traveler_many')
            .trParams({'n': '$travelers'}),
      if (visitorType != null) _translated('ai_visitor_$visitorType', visitorType!),
      if (budget != null)
        '${_formatNumber(budget!)} ${currency ?? ''}'
            '${budgetScope == 'per_person'
            ? ' ${'ai_suffix_per_person'.tr}'
            : budgetScope == 'group'
            ? ' ${'ai_suffix_total'.tr}'
            : ''}'
            .trim(),
      if (pace != null)
        'ai_pace_label'.trParams({'p': _translated('ai_pace_$pace', pace!)}),
      if (limitWalking == true) 'ai_less_walking'.tr,
      ...interests,
    ];
  }

  static String _translated(String key, String fallback) {
    final t = key.tr;
    return t == key ? _capitalize(fallback) : t;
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
