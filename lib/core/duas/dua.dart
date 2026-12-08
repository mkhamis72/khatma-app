/// A dua for an occasion, with where it comes from.
class Dua {
  const Dua({
    required this.text,
    this.femaleText,
    this.note,
    this.count = 1,
    this.source = '',
    this.quran = false,
  });

  final String text;

  /// The wording for a woman, where it differs (duas for the deceased).
  final String? femaleText;

  /// When or how it is said.
  final String? note;
  final int count;

  /// Where it comes from; empty when not given.
  final String source;

  /// Quran text, shown in the Mushaf font.
  final bool quran;

  String textFor({required bool female}) =>
      female ? (femaleText ?? text) : text;
}

/// Duas grouped by occasion: waking, leaving home, travel and so on.
class DuaCategory {
  const DuaCategory({
    required this.id,
    required this.title,
    required this.duas,
  });

  final String id;
  final String title;
  final List<Dua> duas;

  bool get hasFemaleForms => duas.any((d) => d.femaleText != null);
}

/// A dua the user added, kept on the phone.
class CustomDua {
  const CustomDua({required this.id, required this.text, this.title = ''});

  final String id;
  final String text;

  /// When it is said, in the user's words (may be empty).
  final String title;

  Map<String, Object?> toJson() => {'id': id, 'text': text, 'title': title};

  static CustomDua fromJson(Map<String, Object?> j) => CustomDua(
    id: j['id'] as String,
    text: j['text'] as String,
    title: j['title'] as String? ?? '',
  );
}
