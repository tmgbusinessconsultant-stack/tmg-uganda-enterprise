import pathlib, re
# 1. mojibake pairs
pairs = [
  ("\u00e2\u20ac\u201d", "\u2014"), ("\u00e2\u20ac\u00a2", "\u2022"),
  ("\u00e2\u2020\u2019", "\u2192"), ("\u00e2\u2014\u008f", "\u25cf"),
  ("\u00e2\u2013\u00b2", "\u25b2"), ("\u00e2\u0153\u201c", "\u2713"),
  ("\u00e2\u2020\u201d", "\u2194"), ("\u00c2\u00b2", "\u00b2"),
  ("\u00e2\u20ac\u201c", "\u2013"), ("\u00e2\u20ac\u2122", "\u2019"),
  ("\u00e2\u20ac\u02dc", "\u2018"), ("\u00e2\u20ac\u0153", "\u201c"),
  ("\u00e2\u20ac\u009d", "\u201d"), ("\u00e2\u20ac\u00a6", "\u2026"),
  ("\u00e2\u201a\u00ac", "\u20ac"),
]
# 2. emoji ranges to DELETE - classic look, no emoji
emoji_re = re.compile("[\U0001F000-\U0001FAFF\u2600-\u27BF\u2300-\u23FF\u2B00-\u2BFF\uFE0F\u200D]+")
files = list(pathlib.Path("lib").rglob("*.dart"))
for p in files:
    data = p.read_bytes().decode("utf-8", errors="ignore")
    orig = data
    for bad, good in pairs:
        data = data.replace(bad, good)
    data, n = emoji_re.subn("", data)
    if data != orig:
        pathlib.Path(str(p)+".bakclassic").write_bytes(orig.encode("utf-8"))
        p.write_text(data, encoding="utf-8")
        print(f"Fixed {p} emoji_removed={n}")
    else:
        print(f"OK {p}")
