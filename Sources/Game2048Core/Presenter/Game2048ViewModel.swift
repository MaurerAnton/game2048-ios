// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation
import Combine

/// Snapshot of AI status bar display values, matching upstream `StatusBar.kt`.
public struct AiStatusDisplay: Equatable, Sendable {
    public let moveSymbol: String
    public let scoreProjected: String
    public let timeTakenMs: String
    public let positionProjected: String

    public init(result: AiResult) {
        self.moveSymbol = result.plyEnum.symbol
        self.scoreProjected = "+\(result.moreScore)" + (result.moreScoreMax > result.moreScore ? "..\(result.moreScoreMax)" : "")
        self.timeTakenMs = "\(result.takenMillis)"
        let noteSuffix = result.note ?? ""
        self.positionProjected = "+\(result.moreMoves)" +
            (result.moreMovesMax > result.moreMoves ? "..\(result.moreMovesMax) " : " ") +
            noteSuffix
    }
}

/// Active modal / sheet presentation state.
public enum ActiveGameSheet: String, Equatable, Sendable, Identifiable {
    case none
    case gameMenu
    case bookmarks
    case recentGames
    case help
    case selectTheme
    case selectAiAlgorithm
    case selectBoardSize

    public var id: String { rawValue }
}

/// Full observable ViewModel / Presenter porting upstream `Presenter.kt`, `Model.kt`, and `BoardViews.kt`
/// with zero KorGE dependencies so it runs identically on iOS SwiftUI and in unit tests.
@MainActor
public final class Game2048ViewModel: ObservableObject {
    public let context: GameContext
    public let model: Model
    public let aiPlayer: AiPlayer

    @Published public private(set) var boardViews: BoardViews
    @Published public private(set) var appBarButtons: [AppBarButtonsEnum] = []
    @Published public private(set) var gamePosition: GamePosition
    @Published public private(set) var score: Int = 0
    @Published public private(set) var bestScore: Int = 0
    @Published public private(set) var moveNumber: Int = 1
    @Published public private(set) var retries: Int = 0
    @Published public private(set) var playedSeconds: Int = 0
    @Published public private(set) var isClockRunning: Bool = false
    @Published public private(set) var isBookmarked: Bool = false
    @Published public private(set) var canUndo: Bool = false
    @Published public private(set) var canRedo: Bool = false
    @Published public private(set) var isGameOver: Bool = false
    @Published public private(set) var gameModeSnapshot: GameMode.Data
    @Published public private(set) var statusBar: AiStatusDisplay?
    @Published public private(set) var recentGames: [ShortRecord] = []
    @Published public private(set) var bookmarks: [GamePosition] = []
    @Published public private(set) var boardSize: BoardSizeEnum
    @Published public private(set) var settings: Settings
    @Published public private(set) var activeSheet: ActiveGameSheet = .none
    @Published public private(set) var isPresenting: Bool = false
    @Published public private(set) var presentedCounter: Int = 0
    @Published public private(set) var demoBlocks: [PresentedBlock] = []
    @Published public private(set) var currentGameId: Int = Settings.stubGameId
    @Published public var shareDocumentPayload: SharePayload?
    @Published public private(set) var alertMessage: String?
    @Published public var isAITipVisible: Bool = false

    /// Visual pulse counter incremented on merges/placements to drive SwiftUI tile animations.
    @Published public private(set) var animationGeneration: Int = 0

    public var clockTimer: Timer?
    private var automationTask: Task<Void, Never>?
    private var aiTipTask: Task<Void, Never>?

    public init(context: GameContext? = nil, history: History? = nil, systemIsDark: Bool = false) {
        let ctx = context ?? GameContext(storage: InMemoryStorage())
        let hist = history ?? History.load(context: ctx)
        self.context = ctx
        self.model = Model(history: hist)
        self.aiPlayer = AiPlayer(context: ctx)
        self.boardViews = BoardViews()
        self.boardSize = ctx.settings.boardSize
        self.settings = ctx.settings
        self.gamePosition = model.gamePosition
        self.gameModeSnapshot = hist.gameMode.snapshot
        self.currentGameId = hist.currentGame.id
        _ = systemIsDark
    }

    /// Entry point matching `Presenter.onAppEntry()`.
    public func onAppEntry() {
        let game = model.history.currentGame
        startClockTimerIfNeeded()
        if game.isEmpty {
            if model.history.recentGames.isEmpty {
                activeSheet = .help
            } else {
                onTryAgainClick()
            }
        } else {
            _ = model.composerPly(position: game.shortRecord.finalPosition, isRedo: true)
            boardViews.load(position: model.gamePosition)
            if model.history.currentGame.shortRecord.board.boardSize != context.settings.boardSize {
                context.update { $0.with(boardSize: model.history.currentGame.shortRecord.board.boardSize) }
            }
            boardSize = model.history.currentGame.shortRecord.board.boardSize
            syncUI()
        }
    }

    // MARK: - Timer & Sync

    public func startClockTimerIfNeeded() {
        guard clockTimer == nil else { return }
        clockTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tickClock()
            }
        }
    }

    public func stopClockTimer() {
        clockTimer?.invalidate()
        clockTimer = nil
    }

    public func tickClock() {
        let secs = model.gameClock.playedSeconds
        if secs != playedSeconds {
            playedSeconds = secs
        }
    }

    public func syncUI() {
        let pos = model.gamePosition
        let settingsNow = context.settings
        let mode = model.gameMode.snapshot
        self.gamePosition = pos
        self.score = pos.score
        self.bestScore = model.bestScore
        self.moveNumber = pos.moveNumber
        self.retries = pos.retries
        self.playedSeconds = pos.gameClock.playedSeconds
        self.isClockRunning = pos.gameClock.started
        self.isBookmarked = model.isBookmarked
        self.canUndo = model.canUndo()
        self.canRedo = model.canRedo()
        self.boardSize = settingsNow.boardSize
        self.settings = settingsNow
        self.gameModeSnapshot = mode
        self.recentGames = model.history.recentGames
        self.bookmarks = model.history.currentGame.shortRecord.bookmarks
        self.currentGameId = model.history.currentGame.id
        self.isGameOver = model.noMoreMoves() && !model.history.currentGame.isEmpty
        self.appBarButtons = computeButtonsToShow()
    }

    // MARK: - Overlay / Sheet Lifecycle

    public func dismissSheetAndShowMain() {
        activeSheet = .none
        syncUI()
    }

    public func onGameMenuClick() {
        afterStop {
            self.pauseGame()
            self.activeSheet = .gameMenu
            self.syncUI()
        }
    }

    public func onBookmarksClick() {
        afterStop {
            self.pauseGame()
            self.activeSheet = .bookmarks
            self.syncUI()
        }
    }

    public func onRecentClick() {
        afterStop {
            self.pauseGame()
            self.activeSheet = .recentGames
            self.syncUI()
        }
    }

    public func onHelpClick() {
        afterStop {
            self.pauseGame()
            self.activeSheet = .help
            self.syncUI()
        }
    }

    public func onCloseHelpClick() {
        if model.history.currentGame.isEmpty {
            activeSheet = .none
            onTryAgainClick()
        } else {
            dismissSheetAndShowMain()
        }
    }

    public func openSelectTheme() {
        activeSheet = .selectTheme
    }

    public func openSelectAiAlgorithm() {
        activeSheet = .selectAiAlgorithm
    }

    public func openSelectBoardSize() {
        activeSheet = .selectBoardSize
    }

    // MARK: - Mode & AI Controls

    public func onNoMagicClick() {
        stopAutomation()
        model.gameMode.aiEnabled = true
        scheduleAiTipIfEligible()
        syncUI()
    }

    public func onMagicClick() {
        stopAutomation()
        model.gameMode.aiEnabled = false
        if model.gameMode.modeEnum == .aiPlay {
            model.gameMode.modeEnum = .play
            pauseGame()
        }
        syncUI()
    }

    public func onAiStartClick() {
        afterStop {
            guard self.model.gameMode.aiEnabled else { return }
            self.startAiPlay()
        }
    }

    public func onAiStopClick() {
        afterStop {
            self.model.gameMode.modeEnum = .play
            self.pauseGame()
            self.syncUI()
        }
    }

    public func onAiForwardClick() {
        model.gameMode.incrementSpeed()
        syncUI()
    }

    public func onAiAlgorithmSelect(_ selected: AiAlgorithm) {
        context.update { $0.with(aiAlgorithm: selected) }
        activeSheet = .none
        syncUI()
    }

    public func onMoveButtonClick() {
        if model.gameMode.modeEnum == .play {
            onAnimationSpeedChange()
        } else {
            model.gameMode.incrementSpeed()
            syncUI()
        }
    }

    public func onAnimationSpeedChange() {
        afterStop {
            self.pauseGame()
            let previous = self.context.settings.animationSpeed
            let next = previous.change
            self.context.update { $0.with(animationSpeed: next) }
            self.syncUI()
            await self.runAnimationSpeedDemo(speed: next)
        }
    }

    private func runAnimationSpeedDemo(speed: AnimationSpeed) async {
        let height = boardSize.height
        let midY = height / 2
        let from1 = Square(x: 0, y: min(midY, height - 1))
        let to1 = Square(x: boardSize.width - 1, y: min(midY, height - 1))
        let from2 = Square(x: min(1, boardSize.width - 1), y: min(midY + 1, height - 1))
        let to2 = Square(x: boardSize.width - 1, y: min(midY + 1, height - 1))

        let demo1 = PresentedBlock(piece: .n2048, square: from1)
        let demo2 = PresentedBlock(piece: .n4096, square: from2)
        demoBlocks = [demo1, demo2]
        try? await Task.sleep(nanoseconds: 200_000_000)
        if Task.isCancelled {
            demoBlocks = []
            return
        }
        let moveMs = model.gameMode.moveMs
        demoBlocks = [
            PresentedBlock(id: demo1.id, piece: .n2048, square: to1),
            PresentedBlock(id: demo2.id, piece: .n4096, square: to2)
        ]
        try? await Task.sleep(nanoseconds: UInt64(max(moveMs, 120)) * 1_000_000)
        try? await Task.sleep(nanoseconds: 400_000_000)
        demoBlocks = []
        _ = speed
    }

    // MARK: - Swipe & Moves

    public func onSwipe(direction: Direction) {
        switch model.gameMode.modeEnum {
        case .backwards, .forward, .watch:
            switch direction {
            case .left:
                startAutoReplay(mode: .backwards)
            case .right:
                startAutoReplay(mode: .forward)
            case .down:
                onStopClick()
            case .up:
                break
            }

        case .play:
            let plyEnum: PlyEnum
            switch direction {
            case .left: plyEnum = .left
            case .right: plyEnum = .right
            case .up: plyEnum = .up
            case .down: plyEnum = .down
            }
            userMove(plyEnum: plyEnum)

        case .aiPlay:
            switch direction {
            case .left:
                model.gameMode.decrementSpeed()
                if model.gameMode.modeEnum == .play { pauseGame() }
                syncUI()
            case .right:
                model.gameMode.incrementSpeed()
                syncUI()
            case .up, .down:
                onAiStopClick()
            }
        }
    }

    public func userMove(plyEnum: PlyEnum) {
        Task { @MainActor [weak self] in
            await self?.performPresent {
                guard let self = self else { return [] }
                let movePlies = self.model.userMove(plyEnum: plyEnum)
                if movePlies.isEmpty { return [] }
                return movePlies + self.model.randomComputerMove()
            }
        }
    }

    public func computerMove() {
        Task { @MainActor [weak self] in
            await self?.performPresent {
                guard let self = self else { return [] }
                return self.runComputerMove(random: true)
            }
        }
    }

    public func computerMove(placedPiece: PlacedPiece) {
        Task { @MainActor [weak self] in
            await self?.performPresent {
                guard let self = self else { return [] }
                return self.model.computerMove(placedPiece: placedPiece)
            }
        }
    }

    public func composerMove(position: GamePosition) {
        Task { @MainActor [weak self] in
            await self?.performPresent {
                guard let self = self else { return [] }
                return self.model.composerPly(position: position, isRedo: false)
            }
        }
    }

    @discardableResult
    public func runComputerMove(random: Bool = true) -> [Ply] {
        return random ? model.randomComputerMove() : []
    }

    // MARK: - Undo / Redo / Restart / Delete

    public func onUndoClick() {
        afterStop {
            self.pauseGame()
            await self.performUndoSequence()
        }
    }

    public func onRedoClick() {
        afterStop {
            await self.performRedoSequence()
        }
    }

    public func onTryAgainClick() {
        activeSheet = .none
        syncUI()
        afterStop {
            self.pauseGame()
            await self.performPresent {
                self.model.tryAgain()
            }
        }
    }

    public func onDeleteGameClick() {
        activeSheet = .none
        syncUI()
        afterStop {
            self.model.history.deleteCurrent()
            if self.model.history.currentGame.isEmpty {
                await self.performPresent {
                    self.model.tryAgain()
                }
            } else {
                await self.openGame(id: self.model.history.currentGame.id)
            }
        }
    }

    // MARK: - Bookmarks & Recent Games

    public func onBookmarkClick() {
        afterStop {
            self.model.createBookmark()
            self.syncUI()
        }
    }

    public func onBookmarkedClick() {
        afterStop {
            self.model.deleteBookmark()
            self.syncUI()
        }
    }

    public func onGoToBookmarkClick(position: GamePosition) {
        afterStop {
            self.activeSheet = .none
            await self.performPresent {
                self.model.gotoBookmark(position: position)
            }
        }
    }

    public func onHistoryItemClick(id: Int) {
        afterStop {
            self.activeSheet = .none
            await self.openGame(id: id)
        }
    }

    public func openGame(id: Int) async {
        let openGamePlies = model.openGame(id: id)
        let newBoardSize = model.history.currentGame.boardSize
        if newBoardSize != boardSize {
            context.update { $0.with(boardSize: newBoardSize) }
            boardSize = newBoardSize
        }
        await performPresent {
            openGamePlies
        }
    }

    // MARK: - Watch / Replay Controls

    public func onPauseClick() {
        afterStop {
            self.pauseGame()
            self.syncUI()
        }
    }

    public func onPauseEvent() {
        stopAutomation()
        pauseGame()
        syncUI()
    }

    public func onWatchClick() {
        afterStop {
            self.model.gameMode.modeEnum = .play
            self.syncUI()
        }
    }

    public func onPlayClick() {
        afterStop {
            self.model.gameMode.modeEnum = .watch
            self.pauseGame()
            self.syncUI()
        }
    }

    public func onBackwardsClick() {
        startAutoReplay(mode: .backwards)
    }

    public func onForwardClick() {
        startAutoReplay(mode: .forward)
    }

    public func onStopClick() {
        afterStop {
            self.model.gameMode.modeEnum = .watch
            self.syncUI()
        }
    }

    public func onToStartClick() {
        afterStop {
            await self.performPresent {
                self.model.undoToStart() + [Ply.delay()] + self.model.redo()
            }
        }
    }

    public func onToCurrentClick() {
        afterStop {
            await self.performPresent {
                self.model.redoToCurrent()
            }
        }
    }

    // MARK: - Theme, Board Size, Share, Load

    public func onSelectColorTheme(_ theme: ColorThemeEnum) {
        if theme == context.settings.colorThemeEnum {
            activeSheet = .none
            return
        }
        context.update { $0.with(colorThemeEnum: theme) }
        pauseGame()
        activeSheet = .none
        syncUI()
    }

    public func onSelectBoardSize(_ size: BoardSizeEnum) {
        if size == boardSize {
            activeSheet = .none
            return
        }
        context.update { $0.with(boardSize: size) }
        _ = model.tryAgain()
        pauseGame()
        boardViews.load(position: model.gamePosition)
        activeSheet = .none
        syncUI()
    }

    public func onShareClick() {
        activeSheet = .none
        syncUI()
        afterStop {
            let game = self.model.history.currentGame
            let text = game.load().toSharedJsonText()
            self.shareDocumentPayload = SharePayload(
                fileName: game.shortRecord.jsonFileName,
                content: text
            )
        }
    }

    public func onLoadClick(payload: String) {
        activeSheet = .none
        syncUI()
        afterStop {
            _ = self.model.tryAgain()
            await self.performPresent {
                []
            }
            self.loadSharedJson(text: payload)
        }
    }

    @discardableResult
    public func loadSharedJson(text: String) -> Bool {
        let reader = SequenceLineReader(text: text)
        guard reader.hasMore else { return false }
        let history = model.history
        let newId = history.idForNewGame()
        guard let game = GameRecord.fromSharedJson(context: context, reader: reader, newId: newId) else {
            return false
        }
        game.load().save()
        history.loadRecentGames()
        let plies = model.openGame(id: game.id)
        for ply in plies {
            boardViews.applyForward(ply: ply)
        }
        syncUI()
        return true
    }

    // MARK: - Core Present & Playback Loops

    public func performPresent(_ moves: @escaping () -> [Ply]) async {
        await executePresent(moves, animatePly: { ply in
            self.boardViews.applyForward(ply: ply)
        }, reversed: false)
    }

    private func performUndoSequence() async {
        await executePresent({
            self.model.undo() + [Ply.delay()] + self.model.undo() + [Ply.delay()]
        }, animatePly: { ply in
            self.boardViews.applyReversed(ply: ply)
        }, reversed: true)
    }

    private func performRedoSequence() async {
        await executePresent({
            self.model.redo() + [Ply.delay()] + self.model.redo() + [Ply.delay()]
        }, animatePly: { ply in
            self.boardViews.applyForward(ply: ply)
        }, reversed: false)
    }

    private func executePresent(
        _ moves: @escaping () -> [Ply],
        animatePly: @escaping (Ply) -> Void,
        reversed: Bool
    ) async {
        if isPresenting { return }
        isPresenting = true
        presentedCounter += 1
        let plies = moves()
        let speed = model.gameMode.absSpeed
        for ply in plies {
            animatePly(ply)
            animationGeneration += 1
            if speed <= 3, let delayNs = stepSleepNanoseconds(for: ply) {
                try? await Task.sleep(nanoseconds: delayNs)
            }
        }
        if reversed || model.gamePosition.plyNumber <= 0 {
            // ensure board matches final position
            boardViews.load(position: model.gamePosition)
        }
        syncUI()
        isPresenting = false
        scheduleAiTipIfEligible()
    }

    private func stepSleepNanoseconds(for ply: Ply) -> UInt64? {
        if model.gameMode.absSpeed >= 4 || model.gameMode.absSpeed == 0 {
            return nil
        }
        let ms = max(1, model.gameMode.moveMs)
        if case .delay = ply.pieceMoves.first {
            return UInt64(max(ms, 10)) * 1_000_000
        }
        return UInt64(max(ms, 8)) * 1_000_000
    }

    public func pauseGame() {
        stopAutomation()
        let wasPlaying = model.gameMode.isPlaying
        model.pauseGame()
        if model.gameMode.autoPlaying {
            model.gameMode.modeEnum = wasPlaying ? .play : .watch
        }
        statusBar = nil
        syncUI()
    }

    public func stopAutomation() {
        automationTask?.cancel()
        automationTask = nil
        aiTipTask?.cancel()
        aiTipTask = nil
        statusBar = nil
    }

    public func afterStop(_ action: @escaping @MainActor () async -> Void) {
        stopAutomation()
        if model.gameMode.autoPlaying {
            pauseGame()
        }
        Task { @MainActor in
            await action()
            self.syncUI()
        }
    }

    private func startAutoReplay(mode newMode: GameModeEnum) {
        if model.gameMode.modeEnum == newMode, automationTask != nil {
            if newMode == .backwards {
                model.gameMode.decrementSpeed()
            } else {
                model.gameMode.incrementSpeed()
            }
            syncUI()
            return
        }
        afterStop {
            let canReplay = newMode == .backwards ? self.canUndo : self.canRedo
            if !canReplay {
                self.syncUI()
                return
            }
            self.model.gameMode.modeEnum = newMode
            self.syncUI()
            self.automationTask = Task { @MainActor [weak self] in
                guard let self = self else { return }
                while !Task.isCancelled {
                    while self.isPresenting && !Task.isCancelled {
                        try? await Task.sleep(nanoseconds: 15_000_000)
                    }
                    if Task.isCancelled { break }
                    if self.model.gameMode.modeEnum == .backwards && self.canUndo {
                        await self.performUndoSequence()
                    } else if self.model.gameMode.modeEnum == .forward && self.canRedo {
                        await self.performRedoSequence()
                    } else {
                        break
                    }
                }
                if !Task.isCancelled {
                    self.model.gameMode.stop()
                    self.syncUI()
                }
            }
        }
    }

    private func startAiPlay() {
        model.gameMode.modeEnum = .aiPlay
        syncUI()
        automationTask = Task { @MainActor [weak self] in
            guard let self = self else { return }
            await self.aiPlayLoop()
            if !Task.isCancelled && self.model.gameMode.modeEnum == .aiPlay {
                self.model.gameMode.modeEnum = .play
                self.model.pauseGame()
                self.syncUI()
            }
        }
    }

    public func aiPlayLoop() async {
        while !Task.isCancelled && model.gameMode.modeEnum == .aiPlay && !model.noMoreMoves() {
            while isPresenting && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000)
            }
            if Task.isCancelled || model.gameMode.modeEnum != .aiPlay { return }
            let startPos = model.gamePosition
            let result = await aiPlayer.calcNextPlyAsync(position: startPos)
            if Task.isCancelled { return }
            if result.isEmpty { return }
            guard model.gamePosition === startPos, model.gameMode.modeEnum == .aiPlay else { continue }

            let speed = model.gameMode.speed
            if (speed >= 1 && speed <= 3) || result.takenMillis > 500 {
                statusBar = AiStatusDisplay(result: result)
            } else {
                statusBar = nil
            }
            let delayMs = max(1, model.gameMode.delayMs)
            try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
            if Task.isCancelled || isPresenting || model.gamePosition !== startPos || model.gameMode.modeEnum != .aiPlay {
                continue
            }
            userMove(plyEnum: result.plyEnum)
        }
    }

    private func scheduleAiTipIfEligible() {
        aiTipTask?.cancel()
        guard model.gameMode.aiEnabled, model.gameMode.modeEnum == .play else { return }
        let snapshotPos = model.gamePosition
        aiTipTask = Task { @MainActor [weak self] in
            guard let self = self else { return }
            let result = await self.aiPlayer.calcNextPlyAsync(position: snapshotPos)
            if Task.isCancelled { return }
            if self.model.gamePosition === snapshotPos,
               self.model.gameMode.aiEnabled,
               self.model.gameMode.modeEnum == .play,
               !result.isEmpty {
                self.statusBar = AiStatusDisplay(result: result)
            }
        }
    }

    // MARK: - AppBar Logic

    public func computeButtonsToShow() -> [AppBarButtonsEnum] {
        var list: [AppBarButtonsEnum] = []
        switch model.gameMode.modeEnum {
        case .play:
            list.append(.play)
            list.append(model.gameMode.aiEnabled ? .aiOn : .aiOff)
            if model.gameClock.started {
                list.append(.pause)
            } else {
                list.append(.appLogo)
                if !canRedo {
                    list.append(.tryAgain)
                }
            }
            list.append(isBookmarked ? .bookmarked : .bookmark)
            if model.gameMode.aiEnabled {
                list.append(.aiStart)
            }
            if canUndo {
                list.append(.undo)
            }
            list.append(canRedo ? .redo : .redoPlaceholder)
            list.append(.gameMenu)

        case .aiPlay:
            list.append(.play)
            list.append(.aiOn)
            list.append(.bookmarkPlaceholder)
            list.append(.aiStop)
            list.append(.aiForward)

        default:
            list.append(.watch)
            if moveNumber > 1 && isBookmarked {
                list.append(.bookmarked)
            } else {
                list.append(.bookmarkPlaceholder)
            }
            if canUndo {
                if model.gameMode.speed == -model.gameMode.maxSpeed {
                    list.append(.toStart)
                } else {
                    list.append(.backwards)
                }
            }
            if model.gameMode.modeEnum == .watch {
                list.append(.appLogo)
                list.append(.stopPlaceholder)
            } else {
                list.append(.stop)
            }
            if canRedo {
                if model.gameMode.speed == model.gameMode.maxSpeed {
                    list.append(.toCurrent)
                } else {
                    list.append(.forward)
                }
            } else {
                list.append(.forwardPlaceholder)
            }
            if model.gameMode.modeEnum == .watch {
                list.append(.gameMenu)
            }
        }
        return list
    }
}

/// Payload passed to SwiftUI Share Sheet / file export.
public struct SharePayload: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let fileName: String
    public let content: String

    public init(fileName: String, content: String) {
        self.fileName = fileName
        self.content = content
    }
}

private extension Settings {
    func with(
        allowResultingTileToMerge: Bool? = nil,
        allowUndo: Bool? = nil,
        boardSize: BoardSizeEnum? = nil,
        colorThemeEnum: ColorThemeEnum? = nil,
        aiAlgorithm: AiAlgorithm? = nil,
        animationSpeed: AnimationSpeed? = nil
    ) -> Settings {
        Settings(
            allowResultingTileToMerge: allowResultingTileToMerge ?? self.allowResultingTileToMerge,
            allowUsersMoveWithoutBlockMoves: self.allowUsersMoveWithoutBlockMoves,
            allowUndo: allowUndo ?? self.allowUndo,
            boardSize: boardSize ?? self.boardSize,
            colorThemeEnum: colorThemeEnum ?? self.colorThemeEnum,
            aiAlgorithm: aiAlgorithm ?? self.aiAlgorithm,
            pliesPageSize: self.pliesPageSize,
            animationSpeed: animationSpeed ?? self.animationSpeed
        )
    }
}
