#!/usr/bin/env bash
# Downloads the raw Turkish Quran + hadith source data, then rebuilds the
# bundled dataset (content.jsonl / content.idx / content.meta) in ../Shared.
#
# Data sources (free, open, no API key):
#   Quran  — https://github.com/fawazahmed0/quran-api  (Diyanet İşleri meal)
#   Hadith — https://github.com/fawazahmed0/hadith-api (Turkish editions)
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p raw

echo "Downloading Quran (Diyanet İşleri)…"
curl -sL "https://cdn.jsdelivr.net/gh/fawazahmed0/quran-api@1/editions/tur-diyanetisleri.json" -o quran-diyanet.json

echo "Downloading Turkish surah names…"
curl -sL "https://cdn.jsdelivr.net/gh/risan/quran-json@3.1.2/dist/chapters/tr/index.json" -o surah-tr.json

for ed in bukhari muslim abudawud tirmidhi nasai ibnmajah malik nawawi; do
  echo "Downloading hadith: $ed…"
  curl -sL "https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/tur-$ed.json" -o "raw/tur-$ed.json"
done

echo "Building dataset…"
python3 build_dataset.py

echo "Installing into ../Shared …"
cp bundle/content.jsonl bundle/content.idx bundle/content.meta ../Shared/
echo "Done."
