//
//  TetrominoFactoryTests.swift
//  TetrisTests
//
//  Created by David Solis on 4/11/26.
//

import Testing

@testable import Tetris

@Suite("Tetromino Factory")
@MainActor
internal struct TetrominoFactoryTests {
  private static func expectedSpawnShapes() -> Set<[[Bool]]> {
    // SRS state 0, documented in tetris-js docs/sources/2-srs_table.txt.
    let expectedRows: [[String]] = [
      ["....", "####", "....", "...."],  // I
      ["#..", "###", "..."],  // J
      ["..#", "###", "..."],  // L
      ["##", "##"],  // O
      [".##", "##.", "..."],  // S
      [".#.", "###", "..."],  // T
      ["##.", ".##", "..."],  // Z
    ]
    let expectedMatrices: [[[Bool]]] = expectedRows.map { rows in
      rows.map { row in row.map { $0 == "#" } }
    }
    return Set(expectedMatrices)
  }

  /// A game's first seven pieces: its current piece, its upcoming pieces, then one more each turn.
  private static func firstSevenShapes(of manager: GameManager) throws -> [[[Bool]]] {
    var shapes: [[[Bool]]] = [manager.currentTetromino.shape]
    shapes += manager.nextTetrominos.map(\.shape)
    while shapes.count < 7 {
      manager.generateNextTetromino()
      shapes.append(try #require(manager.nextTetrominos.last).shape)
    }
    return shapes
  }

  /// Copy the active bag without advancing the game. The old shared generator
  /// exposed no game-owned bag, so the regression can also run on the old build.
  private static func nextPieceInOwnedBag(of manager: GameManager) throws -> Tetromino {
    // Inspect by type so the test doesn't depend on @Observable's storage name.
    let bags: [TetrominoFactory.Bag] = Mirror(reflecting: manager).children.compactMap { child in
      child.value as? TetrominoFactory.Bag
    }
    try #require(bags.count == 1)
    var bag: TetrominoFactory.Bag = try #require(bags.first)
    return bag.draw()
  }

  @Test
  internal func generatesTetrominoWithNonEmptyShape() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(!tetromino.shape.isEmpty)
    let hasAtLeastOneBlock: Bool = tetromino.shape.contains { row in
      row.contains(true)
    }
    #expect(hasAtLeastOneBlock)
  }

  @Test
  internal func generatedTetrominoHasRotations() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(!tetromino.rotations.isEmpty)
  }

  @Test
  internal func generatedTetrominoHasWallKickData() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(!tetromino.wallKickData.isEmpty)
  }

  @Test
  internal func generatedTetrominoStartsAtTopOfBoard() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(tetromino.position.row == 0)
  }

  @Test
  internal func generatedTetrominoStartsNearCenter() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(tetromino.position.column >= 3)
    #expect(tetromino.position.column <= 5)
  }

  @Test
  internal func generatedTetrominoFitsEmptyBoard() {
    let board: [[GameCell]] = Array(
      repeating: Array(repeating: GameCell(), count: 10),
      count: 20
    )
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(tetromino.fitsWithin(gameBoard: board))
  }

  @Test
  internal func generatedTetrominoStartsAtRotationStateZero() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(tetromino.rotationState == 0)
  }

  @Test
  internal func shapeMatchesFirstRotation() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(tetromino.shape == tetromino.rotations[0])
  }

  @Test
  internal func aFreshBagDrawsEachSpawnShapeOnceBeforeRefilling() {
    var bag: TetrominoFactory.Bag = TetrominoFactory.Bag()
    let expectedShapes: Set<[[Bool]]> = Self.expectedSpawnShapes()
    let bagSize: Int = 7

    let first: [[[Bool]]] = (0..<bagSize).map { _ in bag.draw().shape }
    let second: [[[Bool]]] = (0..<bagSize).map { _ in bag.draw().shape }

    #expect(Set(first) == expectedShapes)
    #expect(Set(second) == expectedShapes)
  }

  @Test
  internal func multipleGenerationsProduceDifferentPieces() {
    var shapes: Set<String> = Set<String>()
    for _ in 0..<100 {
      let tetromino: Tetromino = TetrominoFactory.generate()
      let description: String = tetromino.shape.description
      shapes.insert(description)
    }
    #expect(shapes.count > 1)
  }

  @Test
  internal func anotherGameDoesNotTakePiecesFromThisGamesBag() throws {
    let manager: GameManager = try TestStore.makeManager()
    let expected: Tetromino = try Self.nextPieceInOwnedBag(of: manager)
    let other: GameManager = try TestStore.makeManager()
    for _ in 0..<5 {
      other.generateNextTetromino()
    }

    let next: Tetromino = try Self.nextPieceInOwnedBag(of: manager)
    #expect(next.id == expected.id)
    manager.generateNextTetromino()
    #expect(manager.nextTetrominos.last?.id == expected.id)
  }

  @Test
  internal func aNewGameStartsWithAFreshBag() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.generateNextTetromino()
    manager.generateNextTetromino()
    let unplayed: Tetromino = try Self.nextPieceInOwnedBag(of: manager)

    manager.handleAction(.newGame)
    manager.stopGameLoop()

    // Six pieces were drawn from the old bag. The new game must not
    // start with the old bag's last piece, even if its shape matches.
    #expect(manager.currentTetromino.id != unplayed.id)
    let shapes: [[[Bool]]] = try Self.firstSevenShapes(of: manager)
    #expect(Set(shapes) == Self.expectedSpawnShapes())
  }
}
