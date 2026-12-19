//
//  GameManager.swift
//  Tetris
//
//  Created by David Solis on 3/18/24.
//

import SwiftUI

private let minimumStandardDropInterval: TimeInterval = 0.25
private let baseStandardDropInterval: TimeInterval = 0.7
private let standardDropLevelStep: Double = 0.02
private let minimumQuickDropInterval: TimeInterval = 0.03
private let quickDropIntervalFactor: Double = 0.25
private let upcomingTetrominoCount: Int = 3
private let fallbackSpawnWidth: Int = 4
private let spawnCenterDivisor: Int = 2
private let doubleLineCount: Int = 2
private let tripleLineCount: Int = 3
private let tetrisLineCount: Int = 4
private let singleLineScore: Int = 100
private let doubleLineScore: Int = 300
private let tripleLineScore: Int = 500
private let tetrisScore: Int = 800
private let scorePerLevel: Int = 1_000

@MainActor
@Observable
internal class GameManager {
  // MARK: - Properties
  /// The store for the high score and the saved game. Tests pass their own store.
  internal let store: UserDefaults
  private var highScore: Int {
    get { store.integer(forKey: "highScore") }
    set { store.set(newValue, forKey: "highScore") }
  }
  internal var isSessionSaved: Bool {
    get { store.bool(forKey: "isSessionSaved") }
    set { store.set(newValue, forKey: "isSessionSaved") }
  }
  private var gameControllerManager: GameControllerManager?
  internal let rows: Int = 20
  internal let columns: Int = 10
  internal private(set) var gameLoopTask: Task<Void, Never>?
  internal private(set) var hasFastGravityTick: Bool = false
  internal var lockDelayTask: Task<Void, Never>?
  internal private(set) var lockDelayResetCount: Int = 0
  private var lowestRow: Int = 0
  private let maxLockDelayResets: Int = 15
  private let lockDelayInterval: TimeInterval = 0.5
  internal var currentTetromino: Tetromino
  internal var nextTetrominos: [Tetromino]
  internal var heldTetromino: Tetromino?
  internal var canHoldTetromino: Bool = true
  internal var gameBoard: [[GameCell]]
  internal var state: GameState = .gameOver
  internal var score: Int = 0
  internal var level: Int = 1
  internal var standardDropInterval: TimeInterval {
    // Base interval decreases slightly with level, clamped to a sensible minimum
    max(
      minimumStandardDropInterval,
      baseStandardDropInterval - (standardDropLevelStep * Double(level - 1))
    )
  }
  internal var quickDropInterval: TimeInterval {
    // Soft drop should be faster than standard but not instant
    max(minimumQuickDropInterval, standardDropInterval * quickDropIntervalFactor)
  }

  private var isOnSurface: Bool {
    let below: Position = Position(
      row: currentTetromino.position.row + 1,
      column: currentTetromino.position.column
    )
    return !isValidTetrominoPosition(tetromino: currentTetromino, at: below)
  }

  /// A projection of the current tetromino at its landing position.
  internal var ghostTetromino: Tetromino {
    var ghost: Tetromino = Tetromino(
      shape: currentTetromino.shape,
      color: currentTetromino.color,
      position: currentTetromino.position,
      rotations: currentTetromino.rotations,
      wallKickData: currentTetromino.wallKickData
    )
    // Match current rotation state exactly
    ghost.rotationState = currentTetromino.rotationState
    ghost.shape = ghost.rotations[min(max(ghost.rotationState, 0), ghost.rotations.count - 1)]

    // Drop the ghost straight down until it no longer fits
    while true {
      let nextPos: Position = Position(row: ghost.position.row + 1, column: ghost.position.column)
      if isValidTetrominoPosition(tetromino: ghost, at: nextPos) {
        ghost.position = nextPos
      } else {
        break
      }
    }
    return ghost
  }

  // MARK: - Initialization
  internal convenience init() {
    self.init(store: .standard)
  }

  internal init(store: UserDefaults) {
    self.store = store
    currentTetromino = TetrominoFactory.generate()
    nextTetrominos = (0..<upcomingTetrominoCount).map { _ in TetrominoFactory.generate() }
    gameBoard = Array(repeating: Array(repeating: GameCell(), count: columns), count: rows)
    gameControllerManager = GameControllerManager(gameManager: self)
  }

  // MARK: - Spawn Position
  internal func spawnPositionFor(_ tetromino: Tetromino) -> Position {
    let width: Int = tetromino.shape.first?.count ?? fallbackSpawnWidth
    let spawnColumn: Int = max(0, (columns - width) / spawnCenterDivisor)
    let spawnRow: Int = 0
    return Position(row: spawnRow, column: spawnColumn)
  }

  // MARK: - Tetromino Management
  internal func generateNextTetromino() {
    currentTetromino = nextTetrominos.removeFirst()
    nextTetrominos.append(TetrominoFactory.generate())
    canHoldTetromino = true
    cancelLockDelay()

    currentTetromino.shape = currentTetromino.rotations[0]
    currentTetromino.rotationState = 0
    currentTetromino.position = spawnPositionFor(currentTetromino)
    resetLockDelayBudget()

    if !isValidTetrominoPosition(tetromino: currentTetromino, at: currentTetromino.position) {
      state = .gameOver
      isSessionSaved = false
      stopGameLoop()
    }
  }

  private func dropTetromino(isSoftDropping: Bool = false) {
    guard state == .playing else {
      return
    }
    let newPosition: Position = Position(
      row: currentTetromino.position.row + 1,
      column: currentTetromino.position.column
    )
    if isValidTetrominoPosition(tetromino: currentTetromino, at: newPosition) {
      currentTetromino.position = newPosition
      cancelLockDelay()
      noteLowestRow()
    } else if lockDelayTask == nil {
      // Piece hit the surface for the first time — start lock delay
      startLockDelay()
    }
    // Keep gravity running so piece falls if surface disappears
    if state == .playing {
      startGameLoop(withSoftDrop: isSoftDropping)
    }
  }

  // MARK: - Lock Delay

  internal func startLockDelay() {
    lockDelayTask?.cancel()
    lockDelayTask = Task {
      try? await Task.sleep(for: .seconds(lockDelayInterval))
      guard !Task.isCancelled, state == .playing else {
        return
      }
      lockAndSpawnNext()
      if state == .playing { startGameLoop(withSoftDrop: false) }
    }
  }

  internal func resetLockDelay() {
    guard lockDelayTask != nil else {
      return
    }
    if isOnSurface {
      if lockDelayResetCount < maxLockDelayResets {
        lockDelayResetCount += 1
        startLockDelay()
      }
    } else {
      cancelLockDelay()
    }
  }

  internal func cancelLockDelay() {
    lockDelayTask?.cancel()
    lockDelayTask = nil
  }

  /// Gives the current piece a fresh set of lock delay resets, as when it spawns.
  internal func resetLockDelayBudget() {
    lockDelayResetCount = 0
    lowestRow = currentTetromino.position.row
  }

  /// Gives the piece a fresh set of lock delay resets only when it reaches a new lowest row.
  internal func noteLowestRow() {
    if currentTetromino.position.row > lowestRow {
      lowestRow = currentTetromino.position.row
      lockDelayResetCount = 0
    }
  }

  /// Locks the current piece, clears full rows and spawns the next piece.
  ///
  /// After a line clear the game is saved once the next piece is in place, so a saved game
  /// never holds a piece that is already part of the board.
  internal func lockAndSpawnNext() {
    lockTetrominoInPlace()
    let didClearRows: Bool = clearFullRows()
    generateNextTetromino()
    if didClearRows, state == .playing {
      saveGameSession()
    }
  }

  internal func lockTetrominoInPlace() {
    for (rowIndex, row) in currentTetromino.shape.enumerated() {
      for (columnIndex, block) in row.enumerated() {
        guard block else { continue }
        let boardX: Int = currentTetromino.position.column + columnIndex
        let boardY: Int = currentTetromino.position.row + rowIndex

        if gameBoard[safeRow: boardY, safeColumn: boardX] != nil {
          gameBoard[boardY][boardX] = GameCell(isFilled: true, color: currentTetromino.color)
        }
      }
    }
  }

  // MARK: - Board Management
  /// Removes full rows and scores them. Returns whether any row was cleared.
  @discardableResult
  internal func clearFullRows() -> Bool {
    let scores: [Int: Int] = [
      1: singleLineScore,
      doubleLineCount: doubleLineScore,
      tripleLineCount: tripleLineScore,
      tetrisLineCount: tetrisScore,
    ]
    let completedLineIndices: [Int] = gameBoard.indices.filter { row in
      gameBoard[row].allSatisfy(\.isFilled)
    }
    guard !completedLineIndices.isEmpty else {
      return false
    }
    for index in completedLineIndices.reversed() {
      gameBoard.remove(at: index)
    }
    let newLines: [[GameCell]] = Array(
      repeating: Array(repeating: GameCell(), count: columns),
      count: completedLineIndices.count
    )
    gameBoard.insert(contentsOf: newLines, at: 0)
    score += scores[completedLineIndices.count, default: 0]
    level = score / scorePerLevel + 1
    if score > highScore {
      highScore = score
    }
    return true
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

  // MARK: - Ghost Piece

  /// Returns the board coordinates occupied by the ghost tetromino for rendering.
  internal func ghostCells() -> [(row: Int, col: Int)] {
    let ghost: Tetromino = ghostTetromino
    var coords: [(Int, Int)] = []
    for (rowIndex, row) in ghost.shape.enumerated() {
      for (columnIndex, block) in row.enumerated() where block {
        let boardRow: Int = ghost.position.row + rowIndex
        let boardColumn: Int = ghost.position.column + columnIndex
        if gameBoard[safeRow: boardRow, safeColumn: boardColumn] != nil {
          coords.append((boardRow, boardColumn))
        }
      }
    }
    return coords
  }

  // MARK: - Game Loop (Swift Concurrency)
  internal func startGameLoop(withSoftDrop: Bool) {
    stopGameLoop()
    hasFastGravityTick = withSoftDrop
    let interval: TimeInterval = hasFastGravityTick ? quickDropInterval : standardDropInterval
    gameLoopTask = Task {
      try? await Task.sleep(for: .seconds(interval))
      guard !Task.isCancelled, state == .playing else {
        return
      }
      dropTetromino()
    }
  }

  internal func endSoftDrop() {
    guard state == .playing, hasFastGravityTick else {
      return
    }
    startGameLoop(withSoftDrop: false)
  }

  internal func stopGameLoop() {
    gameLoopTask?.cancel()
    gameLoopTask = nil
    hasFastGravityTick = false
  }

  deinit {
    // GameManager lives for the app's lifetime; no cleanup is required.
  }
}
