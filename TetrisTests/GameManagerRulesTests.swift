//
//  GameManagerRulesTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/8/26.
//

import Foundation
import Testing

@testable import Tetris

/// How far apart two drop intervals may be and still count as equal.
private let intervalTolerance: TimeInterval = 1e-9

@Suite("Game Manager Rules")
@MainActor
internal struct GameManagerRulesTests {
  // MARK: - Line clears and scoring

  @Test(arguments: [(1, 100), (2, 300), (3, 500), (4, 800)])
  internal func clearingRowsScoresByCount(rowCount: Int, expectedScore: Int) throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    let rows: [Int] = Array((manager.rows - rowCount)..<manager.rows)
    TestStore.fill(rows: rows, of: manager)
    #expect(manager.clearFullRows())
    #expect(manager.score == expectedScore)
    #expect(TestStore.filledCount(of: manager) == 0)
  }

  @Test
  internal func clearingNothingChangesNothing() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    #expect(!manager.clearFullRows())
    #expect(manager.score == 0)
  }

  @Test
  internal func rowsAboveAClearedRowShiftDown() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    let bottomRow: Int = manager.rows - 1
    TestStore.fill(rows: [bottomRow], of: manager)
    manager.gameBoard[bottomRow - 1][0] = GameCell(isFilled: true, color: nil)
    manager.clearFullRows()
    #expect(manager.gameBoard[bottomRow][0].isFilled)
    #expect(TestStore.filledCount(of: manager) == 1)
  }

  @Test
  internal func levelRisesEveryThousandPoints() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.score = 900
    TestStore.fill(rows: [manager.rows - 1], of: manager)
    manager.clearFullRows()
    #expect(manager.score == 1_000)
    #expect(manager.level == 2)
  }

  @Test
  internal func highScoreFollowsTheScore() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    TestStore.fill(rows: [manager.rows - 1], of: manager)
    manager.clearFullRows()
    #expect(manager.store.integer(forKey: "highScore") == manager.score)
  }

  // MARK: - Locking

  @Test
  internal func hardDropLocksThePieceAndSpawnsTheNext() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    let nextPiece: Tetromino = manager.nextTetrominos[0]
    manager.hardDrop()
    #expect(TestStore.filledCount(of: manager) == 4)
    #expect(manager.currentTetromino.id == nextPiece.id)
    #expect(manager.currentTetromino.position == manager.spawnPositionFor(nextPiece))
  }

  @Test
  internal func lockDelayLocksTheLandedPiece() async throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    defer { manager.stopGameLoop() }
    let landedPiece: Tetromino = manager.currentTetromino
    TestStore.landCurrentPiece(of: manager)
    let lockTask: Task<Void, Never> = try #require(manager.lockDelayTask)
    let clock: ContinuousClock = ContinuousClock()
    let deadline: ContinuousClock.Instant = clock.now + .seconds(1)
    let (completion, signal): (AsyncStream<Bool>, AsyncStream<Bool>.Continuation) =
      AsyncStream<Bool>.makeStream(bufferingPolicy: .bufferingOldest(1))
    // Use a stream so the timeout can end the wait even if the lock task ignores cancellation.
    let observer: Task<Void, Never> = Task.detached {
      await lockTask.value
      signal.yield(clock.now <= deadline)
      signal.finish()
    }
    let timeout: Task<Void, Never> = Task.detached {
      try? await clock.sleep(until: deadline)
      guard !Task.isCancelled else {
        return
      }
      signal.finish()
    }
    defer {
      signal.finish()
      timeout.cancel()
      observer.cancel()
      lockTask.cancel()
    }
    var results: AsyncStream<Bool>.Iterator = completion.makeAsyncIterator()
    let completedOnTime: Bool = await results.next(isolation: #isolation) ?? false
    try #require(completedOnTime, "The lock task did not finish within one second.")
    #expect(TestStore.filledCount(of: manager) == 4)
    #expect(manager.currentTetromino.id != landedPiece.id)
  }

  // MARK: - Hold

  @Test
  internal func holdSwapsTheHeldPieceIn() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    let firstPiece: Tetromino = manager.currentTetromino
    manager.handleAction(.hold)
    let secondPiece: Tetromino = manager.currentTetromino
    manager.canHoldTetromino = true
    manager.handleAction(.hold)
    #expect(manager.heldTetromino?.id == secondPiece.id)
    #expect(manager.currentTetromino.id == firstPiece.id)
    #expect(manager.currentTetromino.position == manager.spawnPositionFor(firstPiece))
    #expect(!manager.canHoldTetromino)
  }

  // MARK: - Soft drop release

  @Test
  internal func endingSoftDropReplacesOnlyTheFastGravityTask() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    defer { manager.stopGameLoop() }
    manager.softDrop()
    let fastTask: Task<Void, Never> = try #require(manager.gameLoopTask)
    let position: Position = manager.currentTetromino.position
    #expect(manager.hasFastGravityTick)

    manager.endSoftDrop()

    let normalTask: Task<Void, Never> = try #require(manager.gameLoopTask)
    #expect(fastTask.isCancelled)
    #expect(normalTask != fastTask)
    #expect(!normalTask.isCancelled)
    #expect(!manager.hasFastGravityTick)
    #expect(manager.currentTetromino.position == position)
    manager.endSoftDrop()
    #expect(manager.gameLoopTask == normalTask)
  }

  @Test
  internal func endingSoftDropPreservesLockDelay() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    defer {
      manager.stopGameLoop()
      manager.cancelLockDelay()
    }
    TestStore.landCurrentPiece(of: manager)
    let lockTask: Task<Void, Never> = try #require(manager.lockDelayTask)

    manager.endSoftDrop()

    #expect(manager.lockDelayTask == lockTask)
    #expect(!lockTask.isCancelled)
  }

  @Test
  internal func endingSoftDropWhilePausedDoesNotStartGravity() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.softDrop()
    manager.handleAction(.pause)

    manager.endSoftDrop()

    #expect(manager.state == .paused)
    #expect(manager.gameLoopTask == nil)
  }

  // MARK: - Game over

  @Test
  internal func spawningIntoAFullBoardEndsTheGame() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    TestStore.fill(rows: [0, 1], of: manager)
    manager.generateNextTetromino()
    #expect(manager.state == .gameOver)
    #expect(!manager.isSessionSaved)
  }

  @Test
  internal func holdSwapWithNoRoomToSpawnEndsTheGame() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.hold)
    manager.hardDrop()
    #expect(manager.canHoldTetromino)
    manager.handleAction(.pause)
    manager.handleAction(.resume)
    #expect(manager.isSessionSaved)
    let held: Tetromino? = manager.heldTetromino
    TestStore.fill(rows: [0, 1], of: manager)
    manager.handleAction(.hold)
    #expect(manager.state == .gameOver)
    #expect(!manager.isSessionSaved)
    #expect(manager.gameLoopTask == nil)
    #expect(manager.heldTetromino == held)
  }

  @Test
  internal func hardDropWithNoRoomForTheNextPieceEndsTheGame() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.pause)
    manager.handleAction(.resume)
    #expect(manager.isSessionSaved)
    // Fill the top two rows except the last column, so no row clears.
    for row in [0, 1] {
      for column in 0..<manager.columns - 1 {
        manager.gameBoard[row][column] = GameCell(isFilled: true, color: nil)
      }
    }
    manager.handleAction(.drop)
    #expect(manager.state == .gameOver)
    #expect(!manager.isSessionSaved)
    #expect(manager.gameLoopTask == nil)
  }

  // MARK: - Gravity

  @Test(arguments: [(1, 0.7), (11, 0.5), (23, 0.26), (24, 0.25), (99, 0.25)])
  internal func gravitySpeedsUpByLevelUntilItsFloor(level: Int, interval: TimeInterval) throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.level = level
    #expect(abs(manager.standardDropInterval - interval) < intervalTolerance)
    #expect(abs(manager.quickDropInterval - interval / 4) < intervalTolerance)
  }

  // MARK: - Leaving the screen

  @Test
  internal func leavingTheScreenPausesAndSavesAGameInProgress() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.pauseForBackground()
    #expect(manager.state == .paused)
    #expect(manager.isSessionSaved)
    #expect(manager.store.data(forKey: "savedGameSession") != nil)
  }

  @Test
  internal func leavingTheScreenLeavesAnEndedGameAlone() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.pauseForBackground()
    #expect(manager.state == .gameOver)
    #expect(!manager.isSessionSaved)
  }

  // MARK: - Save and load

  @Test
  internal func continuingRestoresTheSavedGame() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.moveLeft)
    manager.score = 400
    manager.handleAction(.pause)
    let restored: GameManager = GameManager(store: manager.store)
    #expect(restored.isSessionSaved)
    restored.handleAction(.continueGame)
    #expect(restored.state == .paused)
    #expect(restored.score == 400)
    #expect(restored.currentTetromino == manager.currentTetromino)
    #expect(restored.nextTetrominos == manager.nextTetrominos)
    #expect(restored.gameBoard == manager.gameBoard)
  }

  @Test
  internal func continuingWithoutASavedGameDoesNothing() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.continueGame)
    #expect(manager.state == .gameOver)
    #expect(!manager.isSessionSaved)
  }
}
