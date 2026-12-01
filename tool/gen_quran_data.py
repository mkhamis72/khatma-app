"""Generates lib/domain/quran/quran_data.dart from the quran-meta npm package.

The data is read as text only (no JavaScript is executed).

Usage:
  npm pack quran-meta && mkdir qm && tar xzf quran-meta-*.tgz -C qm
  python3 tool/gen_quran_data.py qm/package/dist/HafsLists-*.js lib/domain/quran/quran_data.dart
"""

import json
import re
import sys

# Where quran-meta's page differs from the King Fahd Complex's own page
# data (tool/gen_mushaf_data.py), the Complex wins: the in-app Mushaf shows
# its pages.
PAGE_FIXES = {(100, 9): 600}


def main(src_path: str, out_path: str) -> None:
    src = open(src_path, encoding="utf-8").read()

    def lst(name):
        m = re.search(r"\t" + name + r": (\[.*?\n\t\])", src, re.S)
        return json.loads(m.group(1))

    # Lists are 1-indexed global ayah ids (index 0 is a placeholder).
    quarters, pages, juzs, surahs = (
        lst("HizbQuarterList"),
        lst("PageList"),
        lst("JuzList"),
        lst("SurahList"),
    )

    def to_surah_ayah(ayah_id):
        s = 1
        while s < 114 and surahs[s + 1][0] <= ayah_id:
            s += 1
        return s, ayah_id - surahs[s][0] + 1

    def page_of(ayah_id):
        p = 1
        while p < 604 and pages[p + 1] <= ayah_id:
            p += 1
        return p

    for j in range(1, 31):
        assert juzs[j] == quarters[(j - 1) * 8 + 1], f"juz {j} misaligned"

    out = [
        "// GENERATED FILE. Do not edit by hand.",
        "// Source: quran-meta (MIT), Hafs riwaya, King Fahd Complex Madani Mushaf (604 pages).",
        "// Regenerate with tool/gen_quran_data.py.",
        "",
        "/// Start of each of the 240 quarters (rub' al-hizb), indexed 0..239.",
        "/// Each entry is (surah, ayah, page).",
        "const List<(int, int, int)> kQuarterStarts = [",
    ]
    for q in range(1, 241):
        s, a = to_surah_ayah(quarters[q])
        page = PAGE_FIXES.get((s, a), page_of(quarters[q]))
        out.append(f"  ({s}, {a}, {page}),")
    out += ["];", "", "/// Surah names (with tashkeel) and ayah counts, indexed 0..113.",
            "const List<(String, int)> kSurahs = ["]
    for i in range(1, 115):
        out.append(f"  ('{surahs[i][4]}', {surahs[i][1]}),")
    out.append("];")
    open(out_path, "w", encoding="utf-8").write("\n".join(out) + "\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
