/// How the admin splits a group khatma. Members claim whole units.
enum DivisionUnit {
  juz(8),
  hizb(4),
  halfHizb(2),
  quarter(1);

  const DivisionUnit(this.quarters);

  /// Size of one unit in quarters.
  final int quarters;

  /// How many units make up the whole Quran.
  int get unitsInQuran => 240 ~/ quarters;
}
