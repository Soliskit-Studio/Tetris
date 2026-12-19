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
  internal func consecutiveBagsContainTheSevenExpectedSpawnShapes() {
    let expectedShapes: Set<[[Bool]]> = Self.expectedSpawnShapes()
    let bagSize: Int = 7
    // Earlier tests may leave a partial bag. Allow up to six leading draws.
    let sampleSize: Int = 3 * bagSize - 1
    let shapes: [[[Bool]]] = (0..<sampleSize).map { _ in
      TetrominoFactory.generate().shape
    }
    #expect(shapes.allSatisfy { expectedShapes.contains($0) })
    let hasTwoCompleteBags: Bool = (0..<bagSize).contains { offset in
      let split: Int = offset + bagSize
      let first: Set<[[Bool]]> = Set(shapes[offset..<split])
      let second: Set<[[Bool]]> = Set(shapes[split..<(split + bagSize)])
      return first == expectedShapes && second == expectedShapes
    }
    #expect(hasTwoCompleteBags)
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
}
