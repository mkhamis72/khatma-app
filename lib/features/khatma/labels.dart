import 'package:material_ui/material_ui.dart';

import '../../core/utils/arabic_numbers.dart';
import '../../domain/khatma/division_unit.dart';
import '../../domain/khatma/khatma.dart';
import '../../domain/khatma/khatma_scope.dart';
import '../../domain/khatma/quarter_range.dart';
import '../../domain/quran/quran.dart';
import '../../l10n/app_localizations.dart';

String n(int v) => arabicNumber(v);

String unitName(AppLocalizations l10n, DivisionUnit unit) => switch (unit) {
  DivisionUnit.juz => l10n.unitJuz,
  DivisionUnit.hizb => l10n.unitHizb,
  DivisionUnit.halfHizb => l10n.unitHalfHizb,
  DivisionUnit.quarter => l10n.unitQuarter,
};

/// Number of the unit (1-based) that starts at [firstQuarter].
int unitIndexOf(DivisionUnit unit, int firstQuarter) =>
    (firstQuarter - 1) ~/ unit.quarters + 1;

/// "الجزء ٣", "الجزء ٣ - الحزب ٥ - النص ١", ...: anything smaller than a
/// juz starts with its juz so readers can find it in a printed Mushaf.
String unitLabel(AppLocalizations l10n, DivisionUnit unit, int index) {
  final q = Quran.quarter((index - 1) * unit.quarters + 1);
  final label = switch (unit) {
    DivisionUnit.juz => l10n.unitLabelJuz(n(index)),
    DivisionUnit.hizb => l10n.unitLabelHizb(n(index)),
    DivisionUnit.halfHizb => l10n.unitLabelHalfHizb(
      n(q.hizb),
      q.positionInHizb == 1 ? l10n.halfFirst : l10n.halfSecond,
    ),
    DivisionUnit.quarter => l10n.unitLabelQuarter(
      n(q.hizb),
      n(q.positionInHizb),
    ),
  };
  return unit == DivisionUnit.juz ? label : l10n.unitInJuz(n(q.juz), label);
}

String quarterLabel(AppLocalizations l10n, int quarter) =>
    unitLabel(l10n, DivisionUnit.quarter, quarter);

String startsAt(
  AppLocalizations l10n,
  int quarter, [
  KhatmaScope scope = KhatmaScope.quran,
]) {
  final (surah, ayah, page) = scope.start(quarter);
  return l10n.unitStartsAt(Quran.surahName(surah), n(ayah), n(page));
}

/// "الجزء ٣" or "من الجزء ٣ لحد الجزء ٥".
String rangeLabel(AppLocalizations l10n, DivisionUnit unit, QuarterRange r) {
  final a = unitIndexOf(unit, r.first);
  final b = unitIndexOf(unit, r.last);
  return a == b
      ? unitLabel(l10n, unit, a)
      : l10n.claimRange(unitLabel(l10n, unit, a), unitLabel(l10n, unit, b));
}

String? dedicationLine(
  AppLocalizations l10n,
  DedicationType? type,
  String? name,
) {
  if (type == null) return null;
  final prefix = switch (type) {
    DedicationType.deceased => l10n.dedicationDeceased,
    DedicationType.healing => l10n.dedicationHealing,
    DedicationType.intention => l10n.dedicationIntention,
  };
  return (name == null || name.isEmpty) ? prefix : '$prefix $name';
}

String formatDate(BuildContext context, DateTime d) {
  final date = MaterialLocalizations.of(context).formatMediumDate(d);
  return Localizations.localeOf(context).languageCode == 'ar'
      ? date.replaceAllMapped(RegExp(r'\d+'), (m) => n(int.parse(m[0]!)))
      : date;
}
