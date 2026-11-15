#!/usr/bin/env python3
import json, struct, os

OUT = "bundle"
os.makedirs(OUT, exist_ok=True)

# Turkish surah names
surahs = {s["id"]: s["translation"] for s in json.load(open("surah-tr.json"))}

collections = {
    "bukhari":  "Sahih-i Buhari",
    "muslim":   "Sahih-i Müslim",
    "abudawud": "Sünen-i Ebu Davud",
    "tirmidhi": "Sünen-i Tirmizi",
    "nasai":    "Sünen-i Nesai",
    "ibnmajah": "Sünen-i İbn Mace",
    "malik":    "Muvatta (İmam Malik)",
    "nawawi":   "Kırk Hadis (İmam Nevevi)",
}

items = []  # (type, reference, text)

# Quran
q = json.load(open("quran-diyanet.json"))["quran"]
for v in q:
    ch, vs, txt = v["chapter"], v["verse"], v["text"].strip()
    if not txt:
        continue
    name = surahs.get(ch, f"Sure {ch}")
    items.append(("q", f"{name} Suresi, {vs}. Ayet", txt))

# Hadith
for key, title in collections.items():
    path = f"raw/tur-{key}.json"
    data = json.load(open(path))["hadiths"]
    for h in data:
        txt = (h.get("text") or "").strip()
        if not txt:
            continue
        num = h.get("hadithnumber")
        ref = f"{title}, Hadis No: {num}" if num is not None else title
        items.append(("h", ref, txt))

print(f"Total items: {len(items)}  (quran={sum(1 for i in items if i[0]=='q')}, hadith={sum(1 for i in items if i[0]=='h')})")

# Write JSONL + offset index
jsonl_path = os.path.join(OUT, "content.jsonl")
idx_path = os.path.join(OUT, "content.idx")
offsets = []
with open(jsonl_path, "wb") as f:
    for (t, r, x) in items:
        obj = json.dumps({"t": t, "r": r, "x": x}, ensure_ascii=False)
        line = (obj + "\n").encode("utf-8")
        start = f.tell()
        f.write(line)
        offsets.append((start, len(line) - 1))  # exclude trailing newline

# idx: magic 'QHW1', count (u32), then count * (offset u32, length u32) little-endian
with open(idx_path, "wb") as f:
    f.write(b"QHW1")
    f.write(struct.pack("<I", len(offsets)))
    for (off, ln) in offsets:
        f.write(struct.pack("<II", off, ln))

print("content.jsonl:", os.path.getsize(jsonl_path), "bytes")
print("content.idx:  ", os.path.getsize(idx_path), "bytes")

# content.meta: the Quran/hadith split. Relies on Quran items being written
# first (they are: the Quran loop above runs before the hadith loop), so Quran
# occupies indices 0..<quran_count and hadiths the rest.
quran_count = sum(1 for i in items if i[0] == "q")
meta = {"quran": quran_count, "hadith": len(items) - quran_count, "total": len(items)}
with open(os.path.join(OUT, "content.meta"), "w") as f:
    json.dump(meta, f)
print("content.meta: ", meta)

# sanity: read back a few random-ish entries via offset
def read_item(i):
    with open(idx_path, "rb") as f:
        f.seek(8 + i*8)
        off, ln = struct.unpack("<II", f.read(8))
    with open(jsonl_path, "rb") as f:
        f.seek(off)
        return json.loads(f.read(ln).decode("utf-8"))

for i in [0, 6, 6236, 6237, len(items)-1]:
    print(i, "->", json.dumps(read_item(i), ensure_ascii=False)[:120])
