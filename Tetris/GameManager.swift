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
  internal typealias LockDelaySleep = @MainActor @Sendable (Duration) async throws -> Void

  // MARK: - Properties
  /// The store for the high score and the saved game. Tests pass their own store.
  internal let store: UserDefaults
  private var highScore: Int {
    get { store.integer(forKey: "highScore") }
    set { store.set(newValue, forKey: "highScore") }
  }
  internal var isSessionSaved: Bool {
    didSet { store.set(isSessionSaved, forKey: savedGameKey("isSessionSaved")) }
  }
  /// Which saved game this one uses. Each open window has its own.
  internal var savedGameNumber: Int = 1
  internal let rows: Int = 20
  internal let columns: Int = 10
  internal private(set) var gameLoopTask: Task<Void, Never>?
  internal private(set) var hasFastGravityTick: Bool = false
  internal var lockDelayTask: Task<Void, Never>?
  internal private(set) var lockDelayResetCount: Int = 0
  private var lowestRow: Int = 0
  private let maxLockDelayResets: Int = 15
  private let lockDelayInterval: TimeInterval = 0.5
  private let lockDelaySleep: LockDelaySleep
  /// Each game draws from its own bag, so games in other windows don't take its pieces.
  internal var bag: TetrominoFactory.Bag = TetrominoFactory.Bag()
  /// A held piece keeps its ID, but each turn as the falling piece is new.
  internal private(set) var fallingPieceTurn: UInt64 = 0
  internal var currentTetromino: Tetromino {
    didSet {
      if oldValue.id != currentTetromino.id {
        fallingPieceTurn &+= 1
      }
    }
  }
  internal var nextTetrominos: [Tetromino]
  internal var heldTetromino: Tetromino?
  internal var canHoldTetromino: Bool = true
  internal var gameBoard: [[GameCell]]
  internal var state: GameState = .gameOver {
    didSet { stateDidChange(from: oldValue) }
  }
  /// Releases held keyboard input before the next game can begin or resume.
  @ObservationIgnored internal var onLeavingPlay: (() -> Void)?
  /// Called when a pause, a new or loaded game or a Hold starts play over.
  @ObservationIgnored internal var onPlayReset: (() -> Void)?
  /// Called with each moment the player can feel, the strongest one when several come together.
  @ObservationIgnored internal var onMoment: ((GameMoment) -> Void)?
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

  internal var fullRowIndices: [Int] {
    gameBoard.indices.filter { row in
      gameBoard[row].allSatisfy(\.isFilled)
    }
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

  internal convenience init(store: UserDefaults) {
    self.init(store: store) { duration in try await Task.sleep(for: duration) }
  }

  internal init(store: UserDefaults, lockDelaySleep: @escaping LockDelaySleep) {
    self.store = store
    self.lockDelaySleep = lockDelaySleep
    isSessionSaved = store.bool(forKey: "isSessionSaved")
    var firstBag: TetrominoFactory.Bag = TetrominoFactory.Bag()
    currentTetromino = firstBag.draw()
    nextTetrominos = (0..<upcomingTetrominoCount).map { _ in firstBag.draw() }
    bag = firstBag
    gameBoard = Array(repeating: Array(repeating: GameCell(), count: columns), count: rows)
  }

  // MARK: - Tetromino Management
  internal func generateNextTetromino() {
    currentTetromino = nextTetrominos.removeFirst()
    nextTetrominos.append(bag.draw())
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
      try? await lockDelaySleep(.seconds(lockDelayInterval))
      guard !Task.isCancelled, state == .playing else {
        return
      }
      lockAndSpawnNext(feeling: .lock)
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
    let completedLineIndices: [Int] = fullRowIndices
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
    // A game starts no tasks until it is played, and the controllers hold it
    // weakly, so an unused game needs no cleanup.
  }
}
