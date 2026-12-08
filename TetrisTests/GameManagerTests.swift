//
//  GameManagerTests.swift
//  TetrisTests
//
//  Created by David Solis on 4/11/26.
//

import Foundation
import Testing

@testable import Tetris

@Suite("Game Manager")
@MainActor
internal struct GameManagerTests {
  @Test
  internal func initialStateIsGameOver() throws {
    let manager: GameManager = try TestStore.makeManager()
    #expect(manager.state == .gameOver)
  }

  @Test
  internal func initialScoreIsZero() throws {
    let manager: GameManager = try TestStore.makeManager()
    #expect(manager.score == 0)
    #expect(manager.level == 1)
  }

  @Test
  internal func initialBoardIsEmpty() throws {
    let manager: GameManager = try TestStore.makeManager()
    let allEmpty: Bool = manager.gameBoard.allSatisfy { row in
      row.allSatisfy { cell in
        cell.isFilled == false
      }
    }
    #expect(allEmpty)
  }

  @Test
  internal func initialBoardDimensions() throws {
    let manager: GameManager = try TestStore.makeManager()
    #expect(manager.gameBoard.count == 20)
    #expect(manager.gameBoard.first?.count == 10)
  }

  @Test
  internal func newGameSetsPlayingState() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    #expect(manager.state == .playing)
  }

  @Test
  internal func newGameResetsScore() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    #expect(manager.score == 0)
    #expect(manager.level == 1)
  }

  @Test
  internal func newGameClearsHeldTetromino() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    #expect(manager.heldTetromino == nil)
    #expect(manager.canHoldTetromino == true)
  }

  @Test
  internal func resumeSetsPlayingState() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)
    #expect(manager.state == .playing)
  }

  @Test
  internal func pauseSetsPausedState() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)
    manager.handleAction(.pause)
    #expect(manager.state == .paused)
  }

  @Test
  internal func moveLeftChangesPosition() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveLeft)
    #expect(manager.currentTetromino.position.column == originalColumn - 1)
  }

  @Test
  internal func moveRightChangesPosition() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveRight)
    #expect(manager.currentTetromino.position.column == originalColumn + 1)
  }

  @Test
  internal func moveDoesNothingWhenPaused() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.pause)

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveLeft)
    #expect(manager.currentTetromino.position.column == originalColumn)
  }

  @Test
  internal func moveDoesNothingWhenGameOver() throws {
    let manager: GameManager = try TestStore.makeManager()

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveLeft)
    #expect(manager.currentTetromino.position.column == originalColumn)
  }

  @Test
  internal func holdSwapsTetrominoOnFirstHold() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    let originalCurrent: Tetromino = manager.currentTetromino
    manager.handleAction(.hold)

    #expect(manager.heldTetromino?.shape == originalCurrent.shape)
    #expect(manager.canHoldTetromino == false)
  }

  @Test
  internal func holdCannotBeUsedTwiceWithoutPlacing() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    manager.handleAction(.hold)
    let afterFirstHold: Tetromino = manager.currentTetromino
    manager.handleAction(.hold)
    #expect(manager.currentTetromino.shape == afterFirstHold.shape)
  }

  @Test
  internal func rotateChangesTetrominoShape() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    let originalState: Int = manager.currentTetromino.rotationState
    manager.handleAction(.rotate)

    let hasMultipleRotations: Bool = manager.currentTetromino.rotations.count > 1
    if hasMultipleRotations {
      #expect(manager.currentTetromino.rotationState != originalState)
    }
  }

  @Test
  internal func rotateDoesNothingWhenNotPlaying() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.pause)

    let originalState: Int = manager.currentTetromino.rotationState
    manager.handleAction(.rotate)
    #expect(manager.currentTetromino.rotationState == originalState)
  }

  @Test
  internal func nextTetrominosAreAssigned() throws {
    let manager: GameManager = try TestStore.makeManager()
    #expect(manager.nextTetrominos.count == 3)
    for tetromino in manager.nextTetrominos {
      #expect(!tetromino.shape.isEmpty)
    }
  }

  @Test
  internal func currentTetrominoIsAssigned() throws {
    let manager: GameManager = try TestStore.makeManager()
    #expect(manager.currentTetromino.shape.isEmpty == false)
  }

  @Test
  internal func savingUsesTheManagersOwnStore() throws {
    let before: Data? = UserDefaults.standard.data(forKey: "savedGameSession")
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.pause)
    #expect(manager.store.data(forKey: "savedGameSession") != nil)
    #expect(UserDefaults.standard.data(forKey: "savedGameSession") == before)
  }

  @Test
  internal func holdSwapCancelsTheLockDelay() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.hold)
    manager.canHoldTetromino = true
    manager.currentTetromino.position = manager.ghostTetromino.position
    manager.startLockDelay()
    #expect(manager.lockDelayTask != nil)
    manager.handleAction(.hold)
    #expect(manager.lockDelayTask == nil)
  }

  @Test
  internal func sidewaysMovesKeepTheGravityTimer() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    let timer: Task<Void, Never>? = manager.gameLoopTask
    manager.handleAction(.moveLeft)
    manager.handleAction(.moveRight)
    #expect(timer != nil)
    #expect(manager.gameLoopTask == timer)
  }

  @Test
  internal func liftingAndLandingAgainKeepsTheResetCount() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    TestStore.landCurrentPiece(of: manager)
    for _ in 0..<3 {
      manager.resetLockDelay()
    }
    #expect(manager.lockDelayResetCount == 3)
    manager.currentTetromino.position.row -= 1
    manager.resetLockDelay()
    #expect(manager.lockDelayTask == nil)
    manager.softDrop()
    manager.softDrop()
    #expect(manager.lockDelayTask != nil)
    #expect(manager.lockDelayResetCount == 3)
  }

  @Test
  internal func reachingANewLowestRowResetsTheCount() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    let ledgeRow: Int = 15
    let ledge: [GameCell] = Array(
      repeating: GameCell(isFilled: true, color: nil),
      count: manager.columns
    )
    manager.gameBoard[ledgeRow] = ledge
    TestStore.landCurrentPiece(of: manager)
    for _ in 0..<3 {
      manager.resetLockDelay()
    }
    #expect(manager.lockDelayResetCount == 3)
    manager.gameBoard[ledgeRow] = Array(repeating: GameCell(), count: manager.columns)
    manager.softDrop()
    #expect(manager.lockDelayResetCount == 0)
  }

  @Test
  internal func lockDelayResetsStopAtTheLimit() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    TestStore.landCurrentPiece(of: manager)
    for _ in 0..<20 {
      manager.resetLockDelay()
    }
    #expect(manager.lockDelayResetCount == 15)
  }

  @Test
  internal func savedGameAfterALineClearHoldsTheNextPiece() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    TestStore.fillBottomRow(of: manager, leavingRoomFor: manager.currentTetromino)
    let lockedPiece: Tetromino = manager.currentTetromino
    let nextPiece: Tetromino = manager.nextTetrominos[0]
    manager.hardDrop()
    #expect(manager.score > 0)
    #expect(manager.isSessionSaved)
    let saved: Data = try #require(manager.store.data(forKey: "savedGameSession"))
    let session: GameSession = try JSONDecoder().decode(GameSession.self, from: saved)
    #expect(session.currentTetromino.id == nextPiece.id)
    #expect(session.currentTetromino.id != lockedPiece.id)
    #expect(session.currentTetromino.fitsWithin(gameBoard: session.gameBoard))
  }
}
