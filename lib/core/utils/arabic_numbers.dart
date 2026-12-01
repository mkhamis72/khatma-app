const _arabicIndic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// Writes [n] with Arabic-Indic digits (١٢٣), as most users expect.
String arabicNumber(int n) => n.toString().split('').map((c) {
  final d = int.tryParse(c);
  return d == null ? c : _arabicIndic[d];
}).join();
