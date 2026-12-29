// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import XCTest

final class Game2048UITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchFreshApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-reset"]
        app.launch()
        return app
    }

    func testHelpDismissesIntoActivePlayable2048Board() throws {
        let app = launchFreshApp()

        // Fresh launch opens Help overlay
        let helpStart = app.buttons["help.startButton"]
        XCTAssertTrue(helpStart.waitForExistence(timeout: 10), "Help sheet should appear on first launch")
        helpStart.tap()

        // Board, AppBar, and ScoreBar appear
        let board = app.otherElements["board.container"]
        XCTAssertTrue(board.waitForExistence(timeout: 10), "Game board should be visible")

        let dirLeft = app.buttons["board.dir.left"]
        let dirDown = app.buttons["board.dir.down"]
        let dirRight = app.buttons["board.dir.right"]
        let dirUp = app.buttons["board.dir.up"]
        XCTAssertTrue(dirLeft.exists && dirDown.exists && dirRight.exists && dirUp.exists)

        // Perform moves so score/clock/undo activates
        dirLeft.tap()
        sleep(1)
        dirDown.tap()
        dirRight.tap()
        dirUp.tap()

        let scoreBar = app.otherElements["scorebar.container"]
        XCTAssertTrue(scoreBar.waitForExistence(timeout: 5), "ScoreBar should exist")

        // Pause button appears once the clock starts
        let pauseButton = app.buttons["appbar.pause"]
        if pauseButton.waitForExistence(timeout: 3) {
            pauseButton.tap()
        }

        // Bookmark toggle works
        let bookmarkBtn = app.buttons["appbar.bookmark"]
        XCTAssertTrue(bookmarkBtn.waitForExistence(timeout: 4), "Bookmark button should be present")
        bookmarkBtn.tap()
        let bookmarkedBtn = app.buttons["appbar.bookmarked"]
        XCTAssertTrue(bookmarkedBtn.waitForExistence(timeout: 4), "Bookmarked button should appear after tap")
    }

    func testUndoRedoBookmarkAndWatchReplayFlow() throws {
        let app = launchFreshApp()

        let helpStart = app.buttons["help.startButton"]
        XCTAssertTrue(helpStart.waitForExistence(timeout: 10))
        helpStart.tap()

        // Make several moves
        let dirLeft = app.buttons["board.dir.left"]
        let dirDown = app.buttons["board.dir.down"]
        let dirRight = app.buttons["board.dir.right"]
        let dirUp = app.buttons["board.dir.up"]

        for _ in 0..<3 {
            dirLeft.tap()
            dirDown.tap()
            dirRight.tap()
            dirUp.tap()
        }

        // Stop clock by pausing to make undo/backwards buttons available
        let pauseBtn = app.buttons["appbar.pause"]
        if pauseBtn.waitForExistence(timeout: 3) {
            pauseBtn.tap()
        }

        // Save bookmark
        let bookmarkBtn = app.buttons["appbar.bookmark"]
        XCTAssertTrue(bookmarkBtn.waitForExistence(timeout: 4))
        bookmarkBtn.tap()
        XCTAssertTrue(app.buttons["appbar.bookmarked"].waitForExistence(timeout: 4))

        // Undo and Redo
        let undoBtn = app.buttons["appbar.undo"]
        XCTAssertTrue(undoBtn.waitForExistence(timeout: 4), "Undo button should be enabled")
        undoBtn.tap()
        let redoBtn = app.buttons["appbar.redo"]
        XCTAssertTrue(redoBtn.waitForExistence(timeout: 4), "Redo button should appear after undo")
        redoBtn.tap()

        // Switch to WATCH mode via Play button then verify Watch button returns
        let playBtn = app.buttons["appbar.play"]
        XCTAssertTrue(playBtn.waitForExistence(timeout: 4))
        playBtn.tap()
        let watchBtn = app.buttons["appbar.watch"]
        XCTAssertTrue(watchBtn.waitForExistence(timeout: 4), "Switching to watch mode shows Watch button")
        watchBtn.tap()
        XCTAssertTrue(app.buttons["appbar.play"].waitForExistence(timeout: 4))
    }

    func testGameMenuSheetContainsAllActionsAndThemeBoardSizeAI() throws {
        let app = launchFreshApp()

        let helpStart = app.buttons["help.startButton"]
        XCTAssertTrue(helpStart.waitForExistence(timeout: 10))
        helpStart.tap()

        let menuBtn = app.buttons["appbar.gameMenu"]
        XCTAssertTrue(menuBtn.waitForExistence(timeout: 6))
        menuBtn.tap()

        XCTAssertTrue(app.buttons["menu.selectTheme"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["menu.bookmarks"].exists)
        XCTAssertTrue(app.buttons["menu.recent"].exists)
        XCTAssertTrue(app.buttons["menu.tryAgain"].exists)
        XCTAssertTrue(app.buttons["menu.share"].exists)
        XCTAssertTrue(app.buttons["menu.load"].exists)
        XCTAssertTrue(app.buttons["menu.selectBoardSize"].exists)
        XCTAssertTrue(app.buttons["menu.help"].exists)

        // Open Select Theme and choose Dark
        app.buttons["menu.selectTheme"].tap()
        let darkOption = app.buttons["theme.option.dark"]
        XCTAssertTrue(darkOption.waitForExistence(timeout: 5))
        darkOption.tap()

        // Reopen menu -> Select Board Size -> choose 5x5
        XCTAssertTrue(menuBtn.waitForExistence(timeout: 5))
        menuBtn.tap()
        let boardSizeBtn = app.buttons["menu.selectBoardSize"]
        XCTAssertTrue(boardSizeBtn.waitForExistence(timeout: 5))
        boardSizeBtn.tap()
        let size5 = app.buttons["boardSize.option.5x5"]
        XCTAssertTrue(size5.waitForExistence(timeout: 5))
        size5.tap()

        // Reopen menu -> enable AI if needed -> Select AI Algorithm
        XCTAssertTrue(menuBtn.waitForExistence(timeout: 5))
        let aiOff = app.buttons["appbar.aiOff"]
        if aiOff.exists {
            aiOff.tap()
        }
        menuBtn.tap()
        let aiAlgBtn = app.buttons["menu.selectAiAlgorithm"]
        XCTAssertTrue(aiAlgBtn.waitForExistence(timeout: 5), "AI algorithm option should be visible when AI is enabled")
        aiAlgBtn.tap()
        let algOption = app.buttons["ai.option.ai_max_score_one"]
        XCTAssertTrue(algOption.waitForExistence(timeout: 5))
        algOption.tap()

        // Start AI play briefly and stop
        let aiStart = app.buttons["appbar.aiStart"]
        XCTAssertTrue(aiStart.waitForExistence(timeout: 5))
        aiStart.tap()
        let aiStop = app.buttons["appbar.aiStop"]
        XCTAssertTrue(aiStop.waitForExistence(timeout: 6), "AI play should show Stop AI button")
        aiStop.tap()

        // Reopen menu -> tap Try Again -> verify menu sheet dismisses back to main game screen
        XCTAssertTrue(menuBtn.waitForExistence(timeout: 5))
        menuBtn.tap()
        let tryAgainBtn = app.buttons["menu.tryAgain"]
        XCTAssertTrue(tryAgainBtn.waitForExistence(timeout: 5))
        tryAgainBtn.tap()
        let dismissed = NSPredicate(format: "exists == false")
        expectation(for: dismissed, evaluatedWith: tryAgainBtn, handler: nil)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.buttons["appbar.gameMenu"].exists)
    }

    func testBookmarksAndRecentGamesSheets() throws {
        let app = launchFreshApp()

        let helpStart = app.buttons["help.startButton"]
        XCTAssertTrue(helpStart.waitForExistence(timeout: 10))
        helpStart.tap()

        // Make a move and restart so a recent game exists
        let dirLeft = app.buttons["board.dir.left"]
        let dirDown = app.buttons["board.dir.down"]
        XCTAssertTrue(dirLeft.waitForExistence(timeout: 6))
        dirLeft.tap()
        dirDown.tap()
        dirLeft.tap()

        let pauseBtn = app.buttons["appbar.pause"]
        if pauseBtn.waitForExistence(timeout: 3) {
            pauseBtn.tap()
        }

        // Bookmark current move
        let bookmarkBtn = app.buttons["appbar.bookmark"]
        if bookmarkBtn.waitForExistence(timeout: 3) {
            bookmarkBtn.tap()
        }

        // Open Game Menu -> Bookmarks
        let menuBtn = app.buttons["appbar.gameMenu"]
        XCTAssertTrue(menuBtn.waitForExistence(timeout: 6))
        menuBtn.tap()
        let bookmarksMenu = app.buttons["menu.bookmarks"]
        XCTAssertTrue(bookmarksMenu.waitForExistence(timeout: 5))
        bookmarksMenu.tap()
        XCTAssertTrue(app.staticTexts["Go to bookmark"].waitForExistence(timeout: 5))
        app.buttons["sheet.closeButton"].tap()

        // Open Game Menu -> Recent Games
        XCTAssertTrue(menuBtn.waitForExistence(timeout: 5))
        menuBtn.tap()
        let recentMenu = app.buttons["menu.recent"]
        XCTAssertTrue(recentMenu.waitForExistence(timeout: 5))
        recentMenu.tap()
        XCTAssertTrue(app.staticTexts["Recent games"].waitForExistence(timeout: 5))
        app.buttons["sheet.closeButton"].tap()
    }
}
