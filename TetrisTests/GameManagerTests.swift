//
//  GameManagerTests.swift
//  TetrisTests
//
//  Created by David Solis on 4/11/26.
//

import Testing

@testable import Tetris

@Suite("Game Manager")
@MainActor
internal struct GameManagerTests {

  @Test
  internal func initialStateIsGameOver() {
    let manager: GameManager = GameManager()
    #expect(manager.state == .gameOver)
  }

  @Test
  internal func initialScoreIsZero() {
    let manager: GameManager = GameManager()
    #expect(manager.score == 0)
    #expect(manager.level == 1)
  }

  @Test
  internal func initialBoardIsEmpty() {
    let manager: GameManager = GameManager()
    let allEmpty: Bool = manager.gameBoard.allSatisfy { row in
      row.allSatisfy { cell in
        cell.isFilled == false
      }
    }
    #expect(allEmpty)
  }

  @Test
  internal func initialBoardDimensions() {
    let manager: GameManager = GameManager()
    #expect(manager.gameBoard.count == 20)
    #expect(manager.gameBoard.first?.count == 10)
  }

  @Test
  internal func newGameSetsPlayingState() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    #expect(manager.state == .playing)
  }

  @Test
  internal func newGameResetsScore() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    #expect(manager.score == 0)
    #expect(manager.level == 1)
  }

  @Test
  internal func newGameClearsHeldTetromino() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    #expect(manager.heldTetromino == nil)
    #expect(manager.canHoldTetromino == true)
  }

  @Test
  internal func resumeSetsPlayingState() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)
    #expect(manager.state == .playing)
  }

  @Test
  internal func pauseSetsPausedState() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)
    manager.handleAction(.pause)
    #expect(manager.state == .paused)
  }

  @Test
  internal func moveLeftChangesPosition() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveLeft)
    #expect(manager.currentTetromino.position.column == originalColumn - 1)
  }

  @Test
  internal func moveRightChangesPosition() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveRight)
    #expect(manager.currentTetromino.position.column == originalColumn + 1)
  }

  @Test
  internal func moveDoesNothingWhenPaused() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.pause)

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveLeft)
    #expect(manager.currentTetromino.position.column == originalColumn)
  }

  @Test
  internal func moveDoesNothingWhenGameOver() {
    let manager: GameManager = GameManager()

    let originalColumn: Int = manager.currentTetromino.position.column
    manager.handleAction(.moveLeft)
    #expect(manager.currentTetromino.position.column == originalColumn)
  }

  @Test
  internal func holdSwapsTetrominoOnFirstHold() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    let originalCurrent: Tetromino = manager.currentTetromino
    manager.handleAction(.hold)

    #expect(manager.heldTetromino?.shape == originalCurrent.shape)
    #expect(manager.canHoldTetromino == false)
  }

  @Test
  internal func holdCannotBeUsedTwiceWithoutPlacing() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.resume)

    manager.handleAction(.hold)
    let afterFirstHold: Tetromino = manager.currentTetromino
    manager.handleAction(.hold)
    #expect(manager.currentTetromino.shape == afterFirstHold.shape)
  }

  @Test
  internal func rotateChangesTetrominoShape() {
    let manager: GameManager = GameManager()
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
  internal func rotateDoesNothingWhenNotPlaying() {
    let manager: GameManager = GameManager()
    manager.handleAction(.newGame)
    manager.handleAction(.pause)

    let originalState: Int = manager.currentTetromino.rotationState
    manager.handleAction(.rotate)
    #expect(manager.currentTetromino.rotationState == originalState)
  }

  @Test
  internal func nextTetrominosAreAssigned() {
    let manager: GameManager = GameManager()
    #expect(manager.nextTetrominos.count == 3)
    for tetromino in manager.nextTetrominos {
      #expect(!tetromino.shape.isEmpty)
    }
  }

  @Test
  internal func currentTetrominoIsAssigned() {
    let manager: GameManager = GameManager()
    #expect(manager.currentTetromino.shape.isEmpty == false)
  }
}
