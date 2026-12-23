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

  /// The first piece from a fresh bag.
  private static func firstDraw() -> Tetromino {
    var bag: TetrominoFactory.Bag = TetrominoFactory.Bag()
    return bag.draw()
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

  @Test
  internal func generatesTetrominoWithNonEmptyShape() {
    let tetromino: Tetromino = Self.firstDraw()
    #expect(!tetromino.shape.isEmpty)
    let hasAtLeastOneBlock: Bool = tetromino.shape.contains { row in
      row.contains(true)
    }
    #expect(hasAtLeastOneBlock)
  }

  @Test
  internal func generatedTetrominoHasRotations() {
    let tetromino: Tetromino = Self.firstDraw()
    #expect(!tetromino.rotations.isEmpty)
  }

  @Test
  internal func generatedTetrominoHasWallKickData() {
    let tetromino: Tetromino = Self.firstDraw()
    #expect(!tetromino.wallKickData.isEmpty)
  }

  @Test
  internal func generatedTetrominoStartsAtTopOfBoard() {
    let tetromino: Tetromino = Self.firstDraw()
    #expect(tetromino.position.row == 0)
  }

  @Test
  internal func generatedTetrominoStartsNearCenter() {
    let tetromino: Tetromino = Self.firstDraw()
    #expect(tetromino.position.column >= 3)
    #expect(tetromino.position.column <= 5)
  }

  @Test
  internal func generatedTetrominoFitsEmptyBoard() {
    let board: [[GameCell]] = Array(
      repeating: Array(repeating: GameCell(), count: 10),
      count: 20
    )
    let tetromino: Tetromino = Self.firstDraw()
    #expect(tetromino.fitsWithin(gameBoard: board))
  }

  @Test
  internal func generatedTetrominoStartsAtRotationStateZero() {
    let tetromino: Tetromino = Self.firstDraw()
    #expect(tetromino.rotationState == 0)
  }

  @Test
  internal func shapeMatchesFirstRotation() {
    let tetromino: Tetromino = Self.firstDraw()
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
    var bag: TetrominoFactory.Bag = TetrominoFactory.Bag()
    var shapes: Set<String> = Set<String>()
    for _ in 0..<100 {
      let tetromino: Tetromino = bag.draw()
      let description: String = tetromino.shape.description
      shapes.insert(description)
    }
    #expect(shapes.count > 1)
  }

  @Test
  internal func anotherGameDoesNotTakePiecesFromThisGamesBag() throws {
    let manager: GameManager = try TestStore.makeManager()
    let other: GameManager = try TestStore.makeManager()
    for _ in 0..<5 {
      other.generateNextTetromino()
    }

    let shapes: [[[Bool]]] = try Self.firstSevenShapes(of: manager)
    #expect(Set(shapes) == Self.expectedSpawnShapes())
  }

  @Test
  internal func aNewGameStartsWithAFreshBag() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.generateNextTetromino()
    manager.generateNextTetromino()

    manager.handleAction(.newGame)
    manager.stopGameLoop()

    let shapes: [[[Bool]]] = try Self.firstSevenShapes(of: manager)
    #expect(Set(shapes) == Self.expectedSpawnShapes())
  }
}
