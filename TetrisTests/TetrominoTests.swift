//
//  TetrominoTests.swift
//  TetrisTests
//
//  Created by David Solis on 4/11/26.
//

import Testing

@testable import Tetris

@MainActor
@Suite("Tetromino")
internal struct TetrominoTests {

  internal let emptyBoard: [[GameCell]] = Array(
    repeating: Array(repeating: GameCell(), count: 10),
    count: 20
  )

  @Test
  internal func fitsWithinEmptyBoard() {
    let tetromino: Tetromino = TetrominoFactory.generate()
    #expect(tetromino.fitsWithin(gameBoard: emptyBoard))
  }

  @Test
  internal func doesNotFitBelowBoard() {
    var tetromino: Tetromino = TetrominoFactory.generate()
    tetromino.position = Position(row: 20, column: 4)
    #expect(!tetromino.fitsWithin(gameBoard: emptyBoard))
  }

  @Test
  internal func doesNotFitLeftOfBoard() {
    var tetromino: Tetromino = TetrominoFactory.generate()
    tetromino.position = Position(row: 0, column: -5)
    #expect(!tetromino.fitsWithin(gameBoard: emptyBoard))
  }

  @Test
  internal func doesNotFitRightOfBoard() {
    var tetromino: Tetromino = TetrominoFactory.generate()
    tetromino.position = Position(row: 0, column: 12)
    #expect(!tetromino.fitsWithin(gameBoard: emptyBoard))
  }

  @Test
  internal func doesNotFitOnFilledCell() {
    var board: [[GameCell]] = emptyBoard
    board[1][4] = GameCell(isFilled: true, color: CustomColor(from: .red))

    let tetromino: Tetromino = Tetromino(
      shape: [[true]],
      color: CustomColor(from: .blue),
      position: Position(row: 1, column: 4),
      rotations: [[[true]]],
      wallKickData: [[Position(row: 0, column: 0)]]
    )
    #expect(!tetromino.fitsWithin(gameBoard: board))
  }

  @Test
  internal func fitsOnEmptyCellNextToFilledCell() {
    var board: [[GameCell]] = emptyBoard
    board[1][4] = GameCell(isFilled: true, color: CustomColor(from: .red))

    let tetromino: Tetromino = Tetromino(
      shape: [[true]],
      color: CustomColor(from: .blue),
      position: Position(row: 1, column: 5),
      rotations: [[[true]]],
      wallKickData: [[Position(row: 0, column: 0)]]
    )
    #expect(tetromino.fitsWithin(gameBoard: board))
  }

  @Test
  internal func rotationChangesShape() {
    var tetromino: Tetromino = Tetromino(
      shape: [
        [false, true, false],
        [true, true, true],
        [false, false, false],
      ],
      color: CustomColor(from: .purple),
      position: Position(row: 5, column: 4),
      rotations: [
        [[false, true, false], [true, true, true], [false, false, false]],
        [[false, true], [true, true], [false, true]],
        [[false, false, false], [true, true, true], [false, true, false]],
        [[true, false], [true, true], [true, false]],
      ],
      wallKickData: [
        [Position(row: 0, column: 0)],
        [Position(row: 0, column: 0)],
        [Position(row: 0, column: 0)],
        [Position(row: 0, column: 0)],
      ]
    )

    let originalShape: [[Bool]] = tetromino.shape
    tetromino.rotate(gameBoard: emptyBoard)
    #expect(tetromino.shape != originalShape)
    #expect(tetromino.rotationState == 1)
  }

  @Test
  internal func rotationCyclesBackToOriginal() {
    var tetromino: Tetromino = Tetromino(
      shape: [[true, true], [true, true]],
      color: CustomColor(from: .yellow),
      position: Position(row: 5, column: 4),
      rotations: [[[true, true], [true, true]]],
      wallKickData: [[Position(row: 0, column: 0)]]
    )

    let originalShape: [[Bool]] = tetromino.shape
    tetromino.rotate(gameBoard: emptyBoard)
    #expect(tetromino.shape == originalShape)
  }

  @Test
  internal func identifiableHasUniqueIds() {
    let first: Tetromino = TetrominoFactory.generate()
    let second: Tetromino = TetrominoFactory.generate()
    #expect(first.id != second.id)
  }
}
