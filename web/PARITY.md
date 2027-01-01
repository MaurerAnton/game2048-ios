<!-- SPDX-License-Identifier: AGPL-3.0-only -->
# 2048 Open Fun Web PWA Parity Matrix

- Upstream Android repo: `andstatus/game2048` (`Apache-2.0`, commit `572e317`)
- iOS Swift reference port: `Sources/Game2048Core/` + `Sources/Game2048App/` (6,640 source LOC)
- Web PWA implementation: `web/src/core/` + `web/src/ui/`
- License: `AGPL-3.0-only` (with full upstream Apache-2.0 attribution in `NOTICE` & `LICENSE`)

| Swift / Android Module | Web TypeScript Module | Status |
|---|---|---|
| `Piece.swift`, `BoardSizeEnum.swift`, `ColorTheme.swift`, `AiAlgorithm.swift`, `Direction.swift`, `PlyEnum.swift`, `PlayerEnum.swift`, `Settings.swift` | `web/src/core/pieces.ts` | Complete: all 20 tile ranks (`2..1M`), 6 board sizes (`3x3..8x8`), exact Light & Dark 20-color palettes, 5 AI algorithms, 5 themes, animation speeds |
| `Board.swift`, `GamePosition.swift`, `Ply.swift`, `PieceMove.swift` | `web/src/core/board.ts` | Complete: precomputed O(1) iterate/direction tables, full merge rules (`allowResultingTileToMerge`, `allowUsersMoveWithoutBlockMoves`), forward & reverse replay, retries, game-over detection |
| `AiPlayer.swift` | `web/src/core/ai.ts` | Complete: all 5 algorithms verbatim (`Random`, `Max score one move`, `Max empty blocks`, `Max score N moves`, `Longest random play` with reservoir sampling) + JSON piece move codecs |
| `Game2048ViewModel.swift` | `web/src/core/game2048ViewModel.ts` | Complete: ViewModel state machine, AI suggestion/autoplay, Undo/Redo, bookmarks, recent games, theme/board-size/AI selectors, clean sheet dismissal before Try Again/Delete/Share/Load, JSON export/import |
| `ShortRecord.swift`, `GameRecord.swift`, `SequenceLineReader.swift`, `Settings.swift` | `web/src/core/storageAndJson.ts` | Complete: arbitrary line-ending `SequenceLineReader` with `unRead`, canonical sorted-key JSON matching upstream `GameRecord:2` v2 & v1 compatibility, per-board-size best scores |
| `GamePlies.swift` + `History.swift` | `web/src/core/watchReplay.ts` | Complete: Watch/Replay timeline controller, speed control, bookmark timeline mapping, position forking, full 7,475-ply replay verification |
| `Game2048Analytics` + Expectimax Heuristics | `web/src/core/game2048Analytics.ts` + `web/src/core/solverHeuristics.ts` | Complete: board metrics (free cells, merges, smoothness, monotonicity, corner), 1-ply expectimax with snake evaluation, coordinate notation, fixture summary |
| `MainGameScreen`, `AppBarView`, `ScoreBarView`, `StatusBarView`, `GameBoardView`, `GameSheets` | `web/src/ui/app.ts` + `web/src/styles.css` | Complete: responsive board (3x3..8x8), arrow keyboard + on-screen D-pad, Undo/Redo/Bookmark/AI Suggest/Watch/Menu bar, all modal sheets (Game Menu, Bookmarks, Recent Games, Select Theme, Select Board Size, Select AI Algorithm, Help), boot Help overlay |
| PWA App Shell | `web/manifest.webmanifest` + `web/public/sw.js` + icons + `fixtures/game1.json` | Complete: installable offline PWA caching app shell, icons, and upstream 7,475-ply `game1.json` fixture |
