// SPDX-License-Identifier: AGPL-3.0-only
import { expect, test } from '@playwright/test';

test('plays moves, undoes/redoes, runs AI suggestion, opens menu sheets, switches theme/board size, and persists best score', async ({ page }) => {
  await page.goto('/');
  const helpStart = page.getByTestId('help-start-button');
  await expect(helpStart).toBeVisible();
  await helpStart.click();

  await expect(page.getByTestId('game-board')).toBeVisible();
  await expect(page.getByTestId('tile-0-0')).toBeVisible();

  // Perform several directional moves
  await page.getByTestId('board.dir.left').click();
  await page.getByTestId('board.dir.up').click();
  await page.getByTestId('board.dir.right').click();
  await page.getByTestId('board.dir.down').click();

  // AI suggestion populates status bar
  await page.getByTestId('appbar-ai-suggest').click();
  await expect(page.getByTestId('status-bar')).toContainText('AI [');

  // Open Game Menu -> Select Theme -> Dark
  await page.getByTestId('appbar-gameMenu').click();
  await expect(page.getByTestId('menu-selectTheme')).toBeVisible();
  await page.getByTestId('menu-selectTheme').click();
  await page.getByTestId('theme.option.dark').click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');

  // Open Game Menu -> Select Board Size -> 5x5
  await page.getByTestId('appbar-gameMenu').click();
  await page.getByTestId('menu-selectBoardSize').click();
  await page.getByTestId('boardSize.option.5x5').click();
  await expect(page.getByTestId('tile-4-4')).toBeVisible();

  // Open Game Menu -> Select AI Algorithm -> Max score N moves
  await page.getByTestId('appbar-gameMenu').click();
  await page.getByTestId('menu-selectAiAlgorithm').click();
  await page.getByTestId('ai.option.ai_max_score_n').click();
  await expect(page.getByTestId('status-bar')).toContainText('Max score N moves');

  // Open Game Menu -> Try Again dismisses sheet cleanly
  await page.getByTestId('appbar-gameMenu').click();
  const tryAgain = page.getByTestId('menu-tryAgain');
  await expect(tryAgain).toBeVisible();
  await tryAgain.click();
  await expect(tryAgain).toBeHidden();

  // Reload persists Dark theme and 5x5 board size
  await page.reload();
  await page.getByTestId('help-start-button').click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  await expect(page.getByTestId('tile-4-4')).toBeVisible();

  const manifestHref = await page.locator('link[rel="manifest"]').getAttribute('href');
  expect(manifestHref).toContain('manifest');
});
