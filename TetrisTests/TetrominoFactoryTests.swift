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

  @Test internal func generatesTetrominoWithNonEmptyShape() {
    let tetromino = TetrominoFactory.generate()
    #expect(!tetromino.shape.isEmpty)
    let hasAtLeastOneBlock = tetromino.shape.contains { row in
      row.contains(true)
    }
    #expect(hasAtLeastOneBlock)
  }

  @Test internal func generatedTetrominoHasRotations() {
    let tetromino = TetrominoFactory.generate()
    #expect(!tetromino.rotations.isEmpty)
  }

  @Test internal func generatedTetrominoHasWallKickData() {
    let tetromino = TetrominoFactory.generate()
    #expect(!tetromino.wallKickData.isEmpty)
  }

  @Test internal func generatedTetrominoStartsAtTopOfBoard() {
    let tetromino = TetrominoFactory.generate()
    #expect(tetromino.position.row == 0)
  }

  @Test internal func generatedTetrominoStartsNearCenter() {
    let tetromino = TetrominoFactory.generate()
    #expect(tetromino.position.column >= 3)
    #expect(tetromino.position.column <= 5)
  }

  @Test internal func generatedTetrominoFitsEmptyBoard() {
    let board: [[GameCell]] = Array(
      repeating: Array(repeating: GameCell(), count: 10),
      count: 20
    )
    let tetromino = TetrominoFactory.generate()
    #expect(tetromino.fitsWithin(gameBoard: board))
  }

  @Test internal func generatedTetrominoStartsAtRotationStateZero() {
    let tetromino = TetrominoFactory.generate()
    #expect(tetromino.rotationState == 0)
  }

  @Test internal func shapeMatchesFirstRotation() {
    let tetromino = TetrominoFactory.generate()
    #expect(tetromino.shape == tetromino.rotations[0])
  }

  @Test internal func multipleGenerationsProduceDifferentPieces() {
    var shapes = Set<String>()
    for _ in 0..<100 {
      let tetromino = TetrominoFactory.generate()
      let description = tetromino.shape.description
      shapes.insert(description)
    }
    #expect(shapes.count > 1)
  }
}
