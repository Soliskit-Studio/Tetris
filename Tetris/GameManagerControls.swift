//
//  GameManagerControls.swift
//  Tetris
//
//  Created by David Solis on 3/19/24.
//

import Foundation

private let fallbackSpawnWidth: Int = 4
private let spawnCenterDivisor: Int = 2

extension GameManager {
  // MARK: - Spawn Position
  internal func spawnPositionFor(_ tetromino: Tetromino) -> Position {
    let width: Int = tetromino.shape.first?.count ?? fallbackSpawnWidth
    let spawnColumn: Int = max(0, (columns - width) / spawnCenterDivisor)
    let spawnRow: Int = 0
    return Position(row: spawnRow, column: spawnColumn)
  }

  internal func isValidTetrominoPosition(tetromino: Tetromino, at position: Position) -> Bool {
    let newTetromino: Tetromino = Tetromino(
      shape: tetromino.shape,
      color: tetromino.color,
      position: position,
      rotations: tetromino.rotations,
      wallKickData: tetromino.wallKickData
    )
    return newTetromino.fitsWithin(gameBoard: gameBoard)
  }

  // MARK: - Gameplay Controls
  internal func stateDidChange(from oldState: GameState) {
    if oldState == .playing, state != .playing {
      onLeavingPlay?()
    }
    if state == .paused {
      onPlayReset?()
    }
  }

  internal func handleAction(_ action: PlayerAction) {
    switch action {
    case .newGame:
      resetGameSession()
      state = .playing
      startGameLoop(withSoftDrop: false)

    case .continueGame:
      loadGameSession()

    case .pause:
      state = .paused
      stopGameLoop()
      cancelLockDelay()
      saveGameSession()

    case .resume:
      state = .playing
      startGameLoop(withSoftDrop: false)

    case .moveLeft:
      moveTetromino(horizontalBy: -1)

    case .moveRight:
      moveTetromino(horizontalBy: 1)

    case .hold:
      holdAndStartOver()

    case .rotate:
      rotateTetromino()

    case .drop:
      hardDrop()
    }
  }

  /// Does what a key or button stands for. Pause also resumes a paused game. New Game and
  /// Continue only work once the game is over, so a stray press can't end one.
  internal func handlePress(of action: PlayerAction) {
    switch (action, state) {
    case (.pause, .paused):
      handleAction(.resume)

    case (.continueGame, .paused), (.continueGame, .playing),
      (.newGame, .paused), (.newGame, .playing), (.pause, .gameOver):
      break

    default:
      handleAction(action)
    }
  }

  /// Pauses and saves a game in progress, as when the app leaves the screen.
  internal func pauseForBackground() {
    guard state == .playing else {
      return
    }
    handleAction(.pause)
  }

  internal func softDrop() {
    guard state == .playing else {
      return
    }
    stopGameLoop()
    let newPosition: Position = Position(
      row: currentTetromino.position.row + 1,
      column: currentTetromino.position.column
    )
    if isValidTetrominoPosition(tetromino: currentTetromino, at: newPosition) {
      currentTetromino.position = newPosition
      cancelLockDelay()
      noteLowestRow()
    } else if lockDelayTask == nil {
      startLockDelay()
    }
    if state == .playing {
      startGameLoop(withSoftDrop: true)
    }
  }

  internal func hardDrop() {
    guard state == .playing else {
      return
    }
    cancelLockDelay()
    // Move current piece to the ghost landing position instantly
    let ghost: Tetromino = ghostTetromino
    currentTetromino.position = ghost.position
    lockAndSpawnNext(feeling: .hardDrop)
    if state == .playing {
      startGameLoop(withSoftDrop: false)
    }
  }

  /// Locks the current piece, clears full rows and spawns the next piece.
  ///
  /// After a line clear the game is saved once the next piece is in place, so a saved game
  /// never holds a piece that is already part of the board. Clearing rows or ending the game
  /// is felt in place of `landing`.
  internal func lockAndSpawnNext(feeling landing: GameMoment) {
    lockTetrominoInPlace()
    let clearedRowCount: Int = fullRowIndices.count
    clearFullRows()
    generateNextTetromino()
    if state == .gameOver {
      onMoment?(.gameOver)
    } else if clearedRowCount > 0 {
      saveGameSession()
      onMoment?(.clearedRows(clearedRowCount))
    } else {
      onMoment?(landing)
    }
  }

  private func moveTetromino(horizontalBy deltaX: Int) {
    guard state == .playing else {
      return
    }
    let newPosition: Position = Position(
      row: currentTetromino.position.row,
      column: currentTetromino.position.column + deltaX
    )
    if isValidTetrominoPosition(tetromino: currentTetromino, at: newPosition) {
      currentTetromino.position = newPosition
      resetLockDelay()
    }
  }

  /// Holds the falling piece. A piece that swaps in has not been played yet.
  private func holdAndStartOver() {
    let couldHold: Bool = canHoldTetromino
    holdTetromino()
    if couldHold, !canHoldTetromino, state == .playing {
      onPlayReset?()
    }
  }

  private func holdTetromino() {
    guard state == .playing, canHoldTetromino else {
      return
    }
    stopGameLoop()
    cancelLockDelay()
    if var tetrominoToSwap = heldTetromino {
      // Reset held piece to spawn state
      tetrominoToSwap.shape = tetrominoToSwap.rotations[0]
      tetrominoToSwap.rotationState = 0
      let spawnPos: Position = spawnPositionFor(tetrominoToSwap)
      // Ensure swapped-in piece can spawn; otherwise, game over
      if !isValidTetrominoPosition(tetromino: tetrominoToSwap, at: spawnPos) {
        state = .gameOver
        isSessionSaved = false
        onMoment?(.gameOver)
        return
      }
      // Store current piece (reset to spawn state)
      var pieceToHold: Tetromino = currentTetromino
      pieceToHold.shape = pieceToHold.rotations[0]
      pieceToHold.rotationState = 0
      pieceToHold.position = spawnPositionFor(pieceToHold)
      heldTetromino = pieceToHold
      currentTetromino = tetrominoToSwap
      currentTetromino.position = spawnPos
      resetLockDelayBudget()
      canHoldTetromino = false
    } else {
      var pieceToHold: Tetromino = currentTetromino
      pieceToHold.shape = pieceToHold.rotations[0]
      pieceToHold.rotationState = 0
      pieceToHold.position = spawnPositionFor(pieceToHold)
      heldTetromino = pieceToHold
      // Bring in next piece freshly spawned
      generateNextTetromino()
      canHoldTetromino = false
    }
    if state == .playing {
      startGameLoop(withSoftDrop: false)
    } else {
      onMoment?(.gameOver)
    }
  }

  private func rotateTetromino() {
    guard state == .playing else {
      return
    }
    let previousState: Int = currentTetromino.rotationState
    currentTetromino.rotate(gameBoard: gameBoard)
    if currentTetromino.rotationState != previousState {
      resetLockDelay()
    }
  }
}
