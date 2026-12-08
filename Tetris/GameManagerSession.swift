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
    currentTetromino = TetrominoFactory.generate()
    nextTetrominos = (0..<upcomingTetrominoCount).map { _ in TetrominoFactory.generate() }
    heldTetromino = nil
    canHoldTetromino = true
    cancelLockDelay()
    resetLockDelayBudget()
    isSessionSaved = false
  }

  internal func loadGameSession() {
    guard isSessionSaved, let savedData = store.data(forKey: "savedGameSession"),
      let session = try? JSONDecoder().decode(GameSession.self, from: savedData)
    else {
      // No valid saved session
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
      store.set(encodedData, forKey: "savedGameSession")
      isSessionSaved = true
    } else {
      isSessionSaved = false
    }
  }
}
