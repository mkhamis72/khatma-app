"""Generates assets/quran/hafs_pages.json for the in-app Mushaf.

Source: the npm package @quran.ws/text (CC BY 4.0), file data/hafs.json,
which carries the King Fahd Complex's Hafs text (UthmanicHafs v3.0) with
the printed Madani page and line breaks (UthmanicHafs v2.0 data). The text
is copied verbatim; only the layout is reshaped.

Usage:
  npm pack @quran.ws/text && mkdir qt && tar xzf quran.ws-text-*.tgz -C qt
  python3 tool/gen_mushaf_data.py qt/package/data/hafs.json assets/quran/hafs_pages.json
  cp qt/package/data/UthmanicHafs-v-3.0.ttf assets/fonts/UthmanicHafs-v3.0.ttf

Output: {"pages": [page, ...604]} where a page is a list of lines and a
line is either a string (printed text, words joined by spaces, with waqf
signs and end-of-ayah marks such as ۝٢٥٥) or {"surah": n} for a surah
title, or {"basmalah": true}.
"""

import bisect
import json
import sys

ARABIC_INDIC = "٠١٢٣٤٥٦٧٨٩"


def main(src: str, out: str) -> None:
    d = json.load(open(src, encoding="utf-8"))
    words = d["words"]
    n = len(words)
    types = d["mark_types"]
    marks_at = {}
    for pos, t in d["marks"]:
        marks_at.setdefault(pos, []).append(types[t])
    ayah_starts = d["ayah_starts"]
    surah_starts = d["surah_starts"]
    surahs = d["surahs"]
    # Ayah k ends at the word before ayah k+1 starts.
    ayah_end = {}
    for k in range(len(ayah_starts)):
        end = (ayah_starts[k + 1] if k + 1 < len(ayah_starts) else n) - 1
        s = bisect.bisect_right(surah_starts, ayah_starts[k]) - 1
        number = k - surahs[s]["first_ayah"] + 1
        ayah_end[end] = number

    def token(i):
        t = words[i]
        for mk in marks_at.get(i, []):
            t = mk["sign"] + " " + t if mk["side"] == "before" else t + mk["sign"]
        if i in ayah_end:
            t += " ۝" + "".join(ARABIC_INDIC[int(c)] for c in str(ayah_end[i]))
        return t

    line_starts = d["line_starts"] + [n]
    page_starts = d["page_starts"] + [n]
    surah_at = {w: i + 1 for i, w in enumerate(surah_starts)}

    pages = []
    li = 0
    for p in range(604):
        lines = []
        while li < len(line_starts) - 1 and line_starts[li] < page_starts[p + 1]:
            a, b = line_starts[li], line_starts[li + 1]
            if a in surah_at:
                s = surah_at[a]
                lines.append({"surah": s})
                # Al-Fatihah's basmalah is its first ayah; At-Tawbah has none.
                if s not in (1, 9) and surahs[s - 1]["has_basmalah"]:
                    lines.append({"basmalah": True})
            lines.append(" ".join(token(i) for i in range(a, b)))
            li += 1
        pages.append(lines)

    assert li == len(line_starts) - 1
    odd = [(i + 1, len(p)) for i, p in enumerate(pages) if len(p) != 15]
    print("pages not 15 lines:", odd)
    json.dump({"source": "KFGQPC UthmanicHafs v3.0 text, Madani page/line layout; via @quran.ws/text (CC BY 4.0)",
               "pages": pages},
              open(out, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
