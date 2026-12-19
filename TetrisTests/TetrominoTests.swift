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
  internal func iPieceAgainstTheLeftWallKicksRightToRotate() {
    // The I piece is first among the built-in pieces.
    var piece: Tetromino = TetrominoFactory.allPieces()[0]
    piece.rotationState = 1
    piece.shape = piece.rotations[1]
    // Upright, its blocks sit in the board's first column.
    piece.position = Position(row: 5, column: -2)
    piece.rotate(gameBoard: emptyBoard)
    #expect(piece.rotationState == 2)
    #expect(piece.shape == piece.rotations[2])
    #expect(piece.position == Position(row: 5, column: 0))
  }

  @Test
  internal func tPieceAgainstTheRightWallKicksLeftToRotate() {
    // The T piece is third among the built-in pieces.
    var piece: Tetromino = TetrominoFactory.allPieces()[2]
    piece.rotationState = 3
    piece.shape = piece.rotations[3]
    // Pointing left, its blocks sit in the board's last two columns.
    piece.position = Position(row: 5, column: 8)
    piece.rotate(gameBoard: emptyBoard)
    #expect(piece.rotationState == 0)
    #expect(piece.shape == piece.rotations[0])
    #expect(piece.position == Position(row: 5, column: 7))
  }

  @Test
  internal func rotationWithNoRoomLeavesThePieceAsItWas() {
    var piece: Tetromino = TetrominoFactory.allPieces()[0]
    piece.position = Position(row: 5, column: 3)
    // Fill every cell except the four the flat I piece covers.
    var board: [[GameCell]] = Array(
      repeating: Array(repeating: GameCell(isFilled: true, color: nil), count: 10),
      count: 20
    )
    for column in 3...6 {
      board[6][column] = GameCell()
    }
    #expect(piece.fitsWithin(gameBoard: board))
    let before: Tetromino = piece
    piece.rotate(gameBoard: board)
    #expect(piece == before)
  }

  @Test
  internal func identifiableHasUniqueIds() {
    let first: Tetromino = TetrominoFactory.generate()
    let second: Tetromino = TetrominoFactory.generate()
    #expect(first.id != second.id)
  }
}
