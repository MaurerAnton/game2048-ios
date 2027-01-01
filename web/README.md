<!-- SPDX-License-Identifier: AGPL-3.0-only -->
# 2048 Open Fun Web PWA

Installable offline Progressive Web App (PWA) port of **2048 Open Fun Game** (`andstatus/game2048`, Apache-2.0 -> `AGPL-3.0-only`).

## Features

- 3x3 through 8x8 boards, all 20 tile ranks (`2..1M`), exact Light & Dark 20-tile color palettes
- Complete score, best score per board size, move number, retries counter, Undo/Redo, Bookmark save/jump, and Recent Games persistence
- All **5 upstream AI algorithms** (`Random`, `Max score one move`, `Max empty blocks`, `Max score N moves`, `Longest random play`), AI suggestions in status bar, and Watch AI auto-play
- Upstream-compatible `.game2048.json` v2 concatenated JSON Share/Load (tested against the verbatim 7,475-ply `game1.json` fixture!)
- Keyboard (arrow keys) + on-screen directional controls, modal sheets, and installable PWA Service Worker cache

## Development & Verification

```bash
cd web
npm ci
npm run typecheck
npm run test -- --run --coverage
npm run build
npm run test:e2e
```

```bash
python3 tools/web_tidy.py --spdx AGPL-3.0-only --max-swift-loc 6640 --min-ratio 0.55
```
