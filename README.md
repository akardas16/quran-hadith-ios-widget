# Ayet & Hadis — iOS Widget

An iOS app and Home Screen / Lock Screen **widget** that shows a Turkish **Quran
verse** or **hadith**, rotating automatically **every 4 hours** — fully offline.

## Features

- **4-hour rotation** of content, shown in a widget (small, medium, large) and on
  the Lock Screen (rectangular / inline).
- **Balanced content** — alternates verse → hadith → verse → hadith so Quran
  verses stay well represented even though hadiths vastly outnumber them.
- **Fully offline** — all data is bundled in the app; no network, no API key.
- **Local notifications** at each 4-hour boundary, carrying the exact verse/hadith
  the widget switches to.
- **Reader app** with the current item, its source reference, and a shuffle button.

## How it works

Content selection is **deterministic**: `bucket = floor(now / 4h)`, then a
SplitMix64 hash of the bucket picks the item. Because it's deterministic, the app
and the widget independently compute the **same** item for a given 4-hour window —
so no shared container / App Group is required, and notifications can be
pre-scheduled with the correct upcoming content.

The dataset ships as:

- `Shared/content.jsonl` — one JSON object per line (`{t, r, x}`).
- `Shared/content.idx` — binary offset index (`QHW1` magic + per-item offset/length).
- `Shared/content.meta` — the Quran/hadith split.

The widget reads only the small index and the single requested line via
`FileHandle.seek`, so it never loads the full ~28 MB file into memory (important
for the widget extension's tight memory budget).

## Project layout

| Path | Purpose |
|---|---|
| `MyApp/` | App target — reader UI + notification scheduler |
| `QuranWidget/` | WidgetKit extension (timeline + views) |
| `Shared/` | Model, content store, and the bundled dataset |
| `Scripts/` | Data download + build scripts |

## Regenerating the dataset

```sh
cd Scripts
./fetch_sources.sh   # downloads sources, rebuilds, and installs into ../Shared
```

## Building

Open the project in Xcode, select the **MyApp** scheme, and run. Add the widget
from the Home Screen (long-press → **＋** → "Ayet & Hadis").

## Data sources & attribution

All text data comes from free, open sources:

- **Quran** — Diyanet İşleri meal, via
  [fawazahmed0/quran-api](https://github.com/fawazahmed0/quran-api) (source: Tanzil.net).
- **Hadith** — Turkish editions of the Kütüb-i Sitte, Muvatta and Nevevi's Forty,
  via [fawazahmed0/hadith-api](https://github.com/fawazahmed0/hadith-api).
- **Surah names** — [risan/quran-json](https://github.com/risan/quran-json).

Please review the licensing terms of each upstream source before commercial use.
