//
//  GameManagerSession.swift
//  Tetris
//
//  Created by David Solis on 3/19/24.
//

import Foundation

private let upcomingTetrominoCount: Int = 3

extension GameManager {
  // MARK: - Game State Management
  internal func resetGameSession() {
    state = .paused
    gameBoard = Array(repeating: Array(repeating: GameCell(), count: columns), count: rows)
    score = 0
    level = 1
    bag = TetrominoFactory.Bag()
    currentTetromino = bag.draw()
    nextTetrominos = (0..<upcomingTetrominoCount).map { _ in bag.draw() }
    heldTetromino = nil
    canHoldTetromino = true
    cancelLockDelay()
    resetLockDelayBudget()
    isSessionSaved = false
  }

  internal func loadGameSession() {
    guard isSessionSaved, let savedData = store.data(forKey: savedGameKey("savedGameSession")),
      let session = try? JSONDecoder().decode(GameSession.self, from: savedData),
      isPlayable(session)
    else {
      // No saved session, or one the game can't play safely
      isSessionSaved = false
      return
    }
    state = .paused
    gameBoard = session.gameBoard
    score = session.score
    level = session.level
    currentTetromino = session.currentTetromino
    nextTetrominos = session.nextTetrominos
    heldTetromino = session.heldTetromino
    canHoldTetromino = session.canHoldTetromino
    cancelLockDelay()
    resetLockDelayBudget()
  }

  internal func saveGameSession() {
    let gameSession: GameSession = GameSession(
      gameBoard: gameBoard,
      score: score,
      level: level,
      currentTetromino: currentTetromino,
      nextTetrominos: nextTetrominos,
      heldTetromino: heldTetromino,
      canHoldTetromino: canHoldTetromino
    )
    if let encodedData = try? JSONEncoder().encode(gameSession) {
      store.set(encodedData, forKey: savedGameKey("savedGameSession"))
      isSessionSaved = true
    } else {
      isSessionSaved = false
    }
  }

  /// Saves to and continues the saved game with this number from now on.
  internal func useSavedGame(_ number: Int) {
    savedGameNumber = number
    isSessionSaved = store.bool(forKey: savedGameKey("isSessionSaved"))
  }

  /// The first saved game keeps the plain name, so games saved before windows had their own
  /// still continue.
  internal func savedGameKey(_ name: String) -> String {
    savedGameNumber == 1 ? name : "\(name)\(savedGameNumber)"
  }

  /// Whether a saved session can be played as it is: a full-size board, the usual number of
  /// upcoming pieces, built-in pieces only, and a current piece that fits on the board.
  private func isPlayable(_ session: GameSession) -> Bool {
    let current: Tetromino = session.currentTetromino
    var pieces: [Tetromino] = [current] + session.nextTetrominos
    if let held = session.heldTetromino {
      pieces.append(held)
    }
    let rowLengths: Set<Int> = Set(session.gameBoard.map(\.count))
    let hasOnlyBuiltInPieces: Bool = pieces.allSatisfy { piece in
      TetrominoFactory.isBuiltIn(piece)
    }
    guard session.gameBoard.count == rows,
      rowLengths == [columns],
      session.score >= 0,
      session.level >= 1,
      session.nextTetrominos.count == upcomingTetrominoCount,
      hasOnlyBuiltInPieces,
      hasPlausibleOrigin(current),
      current.fitsWithin(gameBoard: session.gameBoard)
    else {
      return false
    }
    return true
  }

  /// Bounds the decoded origin before placement adds cell offsets. A padded shape may
  /// start above or left of the board, so the occupied cells are checked separately.
  private func hasPlausibleOrigin(_ piece: Tetromino) -> Bool {
    let width: Int = piece.shape.map(\.count).max() ?? 0
    let position: Position = piece.position
    return position.row > -piece.shape.count && position.row < rows
      && position.column > -width && position.column < columns
  }
}
