/// When a dhikr is said.
enum DhikrSlot {
  morning,
  evening,
  both,

  /// The user's own time ([CustomDhikr.minutes]).
  custom,
}

/// One dhikr: its text, how many times to say it, and where it comes from.
class Dhikr {
  const Dhikr({
    required this.id,
    required this.text,
    this.eveningText,
    required this.count,
    this.source,
    required this.slot,
    this.quran = false,
  });

  final String id;
  final String text;

  /// The evening wording where it differs ("أمسينا" for "أصبحنا").
  final String? eveningText;
  final int count;
  final String? source;
  final DhikrSlot slot;

  /// Quran text, shown in the Mushaf font.
  final bool quran;

  bool inMorning() => slot == DhikrSlot.morning || slot == DhikrSlot.both;
  bool inEvening() => slot == DhikrSlot.evening || slot == DhikrSlot.both;

  String textFor({required bool evening}) =>
      evening ? (eveningText ?? text) : text;
}

/// A dhikr the user added, kept on the phone.
class CustomDhikr {
  const CustomDhikr({
    required this.id,
    required this.text,
    required this.count,
    required this.slot,
    this.minutes,
    this.remind = false,
  });

  final String id;
  final String text;
  final int count;

  /// morning, evening or custom (then [minutes] is set).
  final DhikrSlot slot;

  /// Its own time, as minutes after midnight.
  final int? minutes;

  /// A daily notification at [minutes].
  final bool remind;

  Dhikr get asDhikr => Dhikr(id: id, text: text, count: count, slot: slot);

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'count': count,
    'slot': slot.name,
    'minutes': minutes,
    'remind': remind,
  };

  static CustomDhikr fromJson(Map<String, Object?> j) => CustomDhikr(
    id: j['id'] as String,
    text: j['text'] as String,
    count: (j['count'] as num?)?.toInt() ?? 1,
    slot: DhikrSlot.values.asNameMap()[j['slot']] ?? DhikrSlot.morning,
    minutes: (j['minutes'] as num?)?.toInt(),
    remind: j['remind'] as bool? ?? false,
  );
}
