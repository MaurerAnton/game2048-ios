// SPDX-License-Identifier: AGPL-3.0-only
// app.ts - Complete 2048 Open Fun iOS PWA UI with board, arrows, keyboard, AI, Watch/Replay, Bookmarks, Recent Games, and JSON Share/Load

import '../styles.css';
import {
  ALL_AI_ALGORITHMS,
  ALL_BOARD_SIZES,
  ColorThemeEnum,
  PlyEnum,
  aiAlgorithmLabel,
  animationSpeedMultiplier,
  pieceText,
  resolveTheme,
} from '../core/pieces';
import {
  ActiveSheet,
  Game2048ViewModel,
} from '../core/game2048ViewModel';
import {
  analyzeBoard,
  buildTileGridModels,
  formatCoordinateNotation,
} from '../core/game2048Analytics';

let toastTimer: number | undefined;
function showToast(msg: string): void {
  document.querySelector('.toast')?.remove();
  const node = document.createElement('div');
  node.className = 'toast';
  node.setAttribute('role', 'status');
  node.textContent = msg;
  document.body.appendChild(node);
  if (toastTimer !== undefined) window.clearTimeout(toastTimer);
  toastTimer = window.setTimeout(() => node.remove(), 1800);
}

function createApp(root: HTMLElement): void {
  const vm = new Game2048ViewModel(window.localStorage);
  let showBootHelp = true;
  let watchRunning = false;

  const render = (): void => {
    root.innerHTML = '';
    const systemDark =
      typeof window !== 'undefined' &&
      window.matchMedia &&
      window.matchMedia('(prefers-color-scheme: dark)').matches;
    const theme = resolveTheme(vm.settings.colorTheme, systemDark);
    const docEl = document.documentElement;
    docEl.setAttribute('data-theme', theme.isDark ? 'dark' : 'light');
    docEl.style.setProperty('--bg', theme.stageBackground);
    docEl.style.setProperty('--cell-bg', theme.cellBackground);
    docEl.style.setProperty('--btn-bg', theme.buttonBackground);
    docEl.style.setProperty('--text', theme.labelText);
    docEl.style.setProperty('--text-muted', theme.labelTextOver);
    docEl.style.setProperty('--card-bg', theme.myWindowBackground);

    // Top app bar
    const appBar = document.createElement('header');
    appBar.className = 'app-bar';
    const actions = document.createElement('div');
    actions.className = 'app-bar-actions';

    const mkBtn = (label: string, id: string, fn: () => void, extraClass = ''): HTMLButtonElement => {
      const b = document.createElement('button');
      b.className = `btn ${extraClass}`.trim();
      b.setAttribute('data-testid', id);
      b.textContent = label;
      b.addEventListener('click', () => {
        fn();
        render();
      });
      return b;
    };

    actions.appendChild(
      mkBtn('↶ Undo', 'appbar-undo', () => {
        vm.undo();
      }),
    );
    actions.appendChild(
      mkBtn('↷ Redo', 'appbar-redo', () => {
        vm.redo();
      }),
    );
    actions.appendChild(
      mkBtn(vm.isBookmarked ? '★ Saved' : '☆ Bookmark', 'appbar-bookmark', () => {
        vm.toggleBookmark();
        showToast(vm.isBookmarked ? 'Bookmark added' : 'Bookmark removed');
      }),
    );
    actions.appendChild(
      mkBtn('🤖 AI Suggest', 'appbar-ai-suggest', () => {
        vm.requestAiSuggestion();
      }),
    );
    actions.appendChild(
      mkBtn(
        watchRunning ? '⏹ Stop Watch' : '▶ Watch AI',
        'appbar-watch',
        () => {
          watchRunning = !watchRunning;
          if (!watchRunning) return;
          let steps = 0;
          const stepFn = (): void => {
            if (!watchRunning || steps >= 25 || vm.isGameOver) {
              watchRunning = false;
              render();
              return;
            }
            vm.computerMove();
            steps++;
            render();
            window.setTimeout(stepFn, Math.round(160 / animationSpeedMultiplier(vm.settings.animationSpeed)));
          };
          window.setTimeout(stepFn, 80);
        },
      ),
    );
    actions.appendChild(
      mkBtn('☰ Menu', 'appbar-gameMenu', () => {
        vm.openGameMenu();
      }),
    );
    appBar.appendChild(actions);
    root.appendChild(appBar);

    // Score bar
    const scoreBar = document.createElement('section');
    scoreBar.className = 'score-bar';
    scoreBar.setAttribute('data-testid', 'score-bar');
    const addStat = (label: string, value: string, testId: string): void => {
      const box = document.createElement('div');
      box.className = 'stat-box';
      const l = document.createElement('div');
      l.className = 'stat-label';
      l.textContent = label;
      const v = document.createElement('div');
      v.className = 'stat-value';
      v.setAttribute('data-testid', testId);
      v.textContent = value;
      box.append(l, v);
      scoreBar.appendChild(box);
    };
    addStat('Score', String(vm.score), 'stat-score');
    addStat('Best', String(vm.bestScore), 'stat-best');
    addStat('Move', String(vm.moveNumber), 'stat-move');
    addStat('Retries', String(vm.position.retries), 'stat-retries');
    root.appendChild(scoreBar);

    // Status bar (AI suggestion or board metrics)
    const statusBar = document.createElement('div');
    statusBar.className = 'status-bar';
    statusBar.setAttribute('data-testid', 'status-bar');
    const metrics = analyzeBoard(vm.position);
    statusBar.textContent = vm.aiStatus
      ? `AI [${aiAlgorithmLabel(vm.settings.aiAlgorithm)}]: ${vm.aiStatus.moveSymbol} score ${vm.aiStatus.scoreProjected} · moves ${vm.aiStatus.positionProjected} · ${vm.aiStatus.timeTakenMs}ms`
      : `Board ${vm.boardSize} · Free: ${metrics.freeCells} · Max: ${metrics.maxTile ? pieceText(metrics.maxTile) : '—'} · AI: ${aiAlgorithmLabel(vm.settings.aiAlgorithm)}`;
    root.appendChild(statusBar);

    // Game board
    const wrap = document.createElement('div');
    wrap.className = 'board-wrap';
    const boardEl = document.createElement('div');
    boardEl.className = 'game-board';
    boardEl.setAttribute('data-testid', 'game-board');
    boardEl.style.gridTemplateColumns = `repeat(${vm.board.width}, 1fr)`;
    const tileModels = buildTileGridModels(vm.position);
    for (const row of tileModels) {
      for (const cell of row) {
        const tile = document.createElement('div');
        tile.className = `tile-cell${cell.piece !== null ? ' occupied' : ''}`;
        tile.setAttribute('data-testid', `tile-${cell.x}-${cell.y}`);
        if (cell.piece !== null) {
          tile.style.background = theme.pieces[cell.piece];
          tile.style.color = theme.pieceText(cell.piece);
          tile.textContent = cell.text;
          tile.setAttribute('data-value', String(cell.piece));
        }
        boardEl.appendChild(tile);
      }
    }
    wrap.appendChild(boardEl);
    root.appendChild(wrap);

    // Direction controls
    const dirRow = document.createElement('div');
    dirRow.className = 'dir-controls';
    for (const [label, ply, id] of [
      ['←', PlyEnum.Left, 'board.dir.left'],
      ['↑', PlyEnum.Up, 'board.dir.up'],
      ['↓', PlyEnum.Down, 'board.dir.down'],
      ['→', PlyEnum.Right, 'board.dir.right'],
    ] as [string, PlyEnum, string][]) {
      const b = mkBtn(label, id, () => {
        const moved = vm.userMove(ply);
        if (moved && vm.isGameOver) showToast('Game Over');
      }, 'dir-btn');
      dirRow.appendChild(b);
    }
    const restartBtn = mkBtn('↻ New Game', 'btn-new-game', () => vm.tryAgain(), 'primary');
    dirRow.appendChild(restartBtn);
    root.appendChild(dirRow);

    // Optional pause/board state display
    if (vm.activeSheet !== ActiveSheet.None) {
      renderActiveSheet(vm, theme, render, () => {
        vm.dismissSheet();
        render();
      });
    }

    if (showBootHelp) {
      const overlay = document.createElement('div');
      overlay.className = 'boot-overlay';
      overlay.setAttribute('data-testid', 'help-overlay');
      const card = document.createElement('div');
      card.className = 'boot-card';
      const h = document.createElement('h2');
      h.textContent = '2048 Open Fun';
      const p = document.createElement('p');
      p.textContent = `Use the arrow keys or on-screen buttons to slide and merge tiles up to 2048. Active board: ${vm.boardSize}. Try AI suggestions, Watch AI replay, bookmarks, and JSON Share/Load from the Menu!`;
      const start = document.createElement('button');
      start.className = 'btn primary';
      start.setAttribute('data-testid', 'help-start-button');
      start.textContent = 'Play';
      start.addEventListener('click', () => {
        showBootHelp = false;
        render();
      });
      card.append(h, p, start);
      overlay.appendChild(card);
      root.appendChild(overlay);
    }
  };

  window.addEventListener('keydown', (ev) => {
    if (showBootHelp || vm.activeSheet !== ActiveSheet.None) return;
    if (ev.key === 'ArrowLeft') vm.userMove(PlyEnum.Left);
    else if (ev.key === 'ArrowRight') vm.userMove(PlyEnum.Right);
    else if (ev.key === 'ArrowUp') vm.userMove(PlyEnum.Up);
    else if (ev.key === 'ArrowDown') vm.userMove(PlyEnum.Down);
    else return;
    ev.preventDefault();
    render();
  });

  render();
}

function renderActiveSheet(
  vm: Game2048ViewModel,
  theme: ReturnType<typeof resolveTheme>,
  rerender: () => void,
  onClose: () => void,
): void {
  const backdrop = document.createElement('div');
  backdrop.className = 'modal-backdrop';
  backdrop.setAttribute('role', 'dialog');
  backdrop.setAttribute('aria-modal', 'true');
  const card = document.createElement('div');
  card.className = 'modal-card';
  const header = document.createElement('div');
  header.className = 'modal-header';

  const titleMap: Record<ActiveSheet, string> = {
    [ActiveSheet.None]: '',
    [ActiveSheet.GameMenu]: 'Game Menu',
    [ActiveSheet.Bookmarks]: 'Bookmarks',
    [ActiveSheet.RecentGames]: 'Recent Games',
    [ActiveSheet.Help]: 'Help',
    [ActiveSheet.SelectTheme]: 'Select Theme',
    [ActiveSheet.SelectAiAlgorithm]: 'Select AI Algorithm',
    [ActiveSheet.SelectBoardSize]: 'Select Board Size',
  };
  const h2 = document.createElement('h2');
  h2.textContent = titleMap[vm.activeSheet];
  const closeBtn = document.createElement('button');
  closeBtn.className = 'btn';
  closeBtn.setAttribute('data-testid', 'sheet-close');
  closeBtn.textContent = 'Close';
  closeBtn.addEventListener('click', () => {
    backdrop.remove();
    onClose();
  });
  header.append(h2, closeBtn);
  card.appendChild(header);

  const body = document.createElement('div');
  body.className = 'modal-body';

  const mkAction = (label: string, sub: string, id: string, fn: () => void, cls = ''): void => {
    const b = document.createElement('button');
    b.className = `menu-row ${cls}`.trim();
    b.setAttribute('data-testid', id);
    b.textContent = `${label}${sub ? ' — ' + sub : ''}`;
    b.addEventListener('click', () => {
      backdrop.remove();
      fn();
      rerender();
    });
    body.appendChild(b);
  };

  if (vm.activeSheet === ActiveSheet.GameMenu) {
    mkAction('Try Again', 'Start a fresh board', 'menu-tryAgain', () => {
      vm.tryAgain();
      showToast('New game started');
    });
    mkAction('Bookmarks', `${vm.bookmarks.length} saved`, 'menu-bookmarks', () => {
      vm.openBookmarks();
    });
    mkAction('Recent Games', `${vm.recentRecords.length} saved`, 'menu-recent', () => {
      vm.openRecentGames();
    });
    mkAction('Share Game JSON', 'Copy/share .game2048.json', 'menu-share', () => {
      const payload = vm.prepareSharePayload();
      void navigator.clipboard?.writeText(payload.content).catch(() => {});
      showToast(`Shared ${payload.fileName}`);
    });
    mkAction('Load Game JSON', 'Import from clipboard prompt', 'menu-load', () => {
      const text = window.prompt('Paste .game2048.json content:');
      if (text && vm.loadSharedJson(text)) {
        showToast('Game loaded');
      } else if (text) {
        showToast('Invalid game JSON');
      }
    });
    mkAction('Select Theme', vm.settings.colorTheme, 'menu-selectTheme', () => {
      vm.openSelectTheme();
    });
    mkAction('Select Board Size', vm.settings.boardSize, 'menu-selectBoardSize', () => {
      vm.openSelectBoardSize();
    });
    mkAction('Select AI Algorithm', aiAlgorithmLabel(vm.settings.aiAlgorithm), 'menu-selectAiAlgorithm', () => {
      vm.openSelectAiAlgorithm();
    });
    mkAction('Delete Game', 'Remove top recent game', 'menu-delete', () => {
      vm.deleteCurrentGame();
      showToast('Deleted game');
    }, 'danger');
    mkAction('Help', 'Rules & controls', 'menu-help', () => {
      vm.openHelp();
    });
  } else if (vm.activeSheet === ActiveSheet.SelectTheme) {
    for (const [val, label] of [
      [ColorThemeEnum.Light, 'Light'],
      [ColorThemeEnum.Dark, 'Dark'],
      [ColorThemeEnum.DeviceDefault, 'Device Default'],
    ] as [ColorThemeEnum, string][]) {
      mkAction(label, '', `theme.option.${val}`, () => {
        vm.selectTheme(val);
      });
    }
  } else if (vm.activeSheet === ActiveSheet.SelectBoardSize) {
    for (const size of ALL_BOARD_SIZES) {
      mkAction(size, vm.settings.boardSize === size ? '(current)' : '', `boardSize.option.${size}`, () => {
        vm.selectBoardSize(size);
      });
    }
  } else if (vm.activeSheet === ActiveSheet.SelectAiAlgorithm) {
    for (const alg of ALL_AI_ALGORITHMS) {
      mkAction(aiAlgorithmLabel(alg), vm.settings.aiAlgorithm === alg ? '(current)' : '', `ai.option.${alg}`, () => {
        vm.selectAiAlgorithm(alg);
      });
    }
  } else if (vm.activeSheet === ActiveSheet.Bookmarks) {
    if (vm.bookmarks.length === 0) {
      const p = document.createElement('p');
      p.textContent = 'No bookmarks yet.';
      body.appendChild(p);
    } else {
      for (const b of vm.bookmarks) {
        mkAction(`Move ${b.moveNumber} · Score ${b.score}`, `Ply ${b.plyNumber}`, `bookmark-item-${b.plyNumber}`, () => {
          vm.goToBookmark(b);
        });
      }
    }
  } else if (vm.activeSheet === ActiveSheet.RecentGames) {
    if (vm.recentRecords.length === 0) {
      const p = document.createElement('p');
      p.textContent = 'No recent games saved.';
      body.appendChild(p);
    } else {
      for (const r of vm.recentRecords) {
        mkAction(`Score ${r.finalPosition.score}`, `${r.boardSize} · ${r.plies.length} plies`, `recent-game-${r.id}`, () => {
          vm.loadSharedJson(vm.serializeCurrentGame());
        });
      }
    }
  } else if (vm.activeSheet === ActiveSheet.Help) {
    const p = document.createElement('p');
    p.style.color = theme.labelText;
    p.textContent =
      '2048 Open Fun Game supports 3x3 to 8x8 boards, unlimited Undo/Redo, Bookmarks, Watch auto-replay, AI suggestions with all 5 upstream algorithms (Random, Max Score 1, Max Empty N, Max Score N, Longest Random Play), themes, and upstream-compatible .game2048.json import/export.';
    body.appendChild(p);
  }

  card.appendChild(body);
  backdrop.appendChild(card);
  document.body.appendChild(backdrop);
}

const mount = document.getElementById('app');
if (mount) createApp(mount);

if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    void navigator.serviceWorker.register('./sw.js').catch(() => {});
  });
}

export { formatCoordinateNotation };
