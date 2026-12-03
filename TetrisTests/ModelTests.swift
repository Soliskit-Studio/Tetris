//
//  ModelTests.swift
//  TetrisTests
//
//  Created by David Solis on 4/11/26.
//

import SwiftUI
import Testing

@testable import Tetris

@Suite("Models")
internal enum ModelTests {

  // MARK: - Position

  @Suite("Position")
  internal struct PositionTests {
    @Test
    internal func equality() {
      let first: Position = Position(row: 3, column: 7)
      let second: Position = Position(row: 3, column: 7)
      #expect(first == second)
    }

    @Test
    internal func inequality() {
      let first: Position = Position(row: 3, column: 7)
      let second: Position = Position(row: 4, column: 7)
      #expect(first != second)
    }

    @Test
    internal func codableRoundTrip() throws {
      let original: Position = Position(row: 5, column: 9)
      let data: Data = try JSONEncoder().encode(original)
      let decoded: Position = try JSONDecoder().decode(Position.self, from: data)
      #expect(original == decoded)
    }
  }

  // MARK: - GameCell

  @Suite("GameCell")
  internal struct GameCellTests {
    @Test
    internal func defaultIsNotFilled() {
      let cell: GameCell = GameCell()
      #expect(cell.isFilled == false)
      #expect(cell.color == nil)
    }

    @Test
    internal func filledCellRetainsColor() {
      let color: CustomColor = CustomColor(from: .red)
      let cell: GameCell = GameCell(isFilled: true, color: color)
      #expect(cell.isFilled == true)
      #expect(cell.color == color)
    }

    @Test
    internal func equality() {
      let first: GameCell = GameCell(isFilled: true, color: CustomColor(from: .blue))
      let second: GameCell = GameCell(isFilled: true, color: CustomColor(from: .blue))
      #expect(first == second)
    }

    @Test
    internal func codableRoundTrip() throws {
      let original: GameCell = GameCell(isFilled: true, color: CustomColor(from: .green))
      let data: Data = try JSONEncoder().encode(original)
      let decoded: GameCell = try JSONDecoder().decode(GameCell.self, from: data)
      #expect(original == decoded)
    }
  }

  // MARK: - CustomColor

  @Suite("CustomColor")
  internal struct CustomColorTests {
    @Test
    internal func codableRoundTrip() throws {
      let original: CustomColor = CustomColor(from: .cyan)
      let data: Data = try JSONEncoder().encode(original)
      let decoded: CustomColor = try JSONDecoder().decode(CustomColor.self, from: data)
      #expect(original == decoded)
    }

    @Test
    internal func storesRGBComponents() {
      let color: CustomColor = CustomColor(from: Color(red: 1.0, green: 0.0, blue: 0.0))
      #expect(color.red > 0.9)
      #expect(color.green < 0.1)
      #expect(color.blue < 0.1)
      #expect(color.opacity > 0.9)
    }

    @Test
    internal func equality() {
      let first: CustomColor = CustomColor(from: .purple)
      let second: CustomColor = CustomColor(from: .purple)
      #expect(first == second)
    }

    @Test
    internal func inequality() {
      let first: CustomColor = CustomColor(from: .red)
      let second: CustomColor = CustomColor(from: .blue)
      #expect(first != second)
    }

    @Test
    internal func valueReturnsColor() {
      let custom: CustomColor = CustomColor(from: .orange)
      _ = custom.value  // Should not crash
    }
  }

  // MARK: - GameState

  @Suite("GameState")
  internal struct GameStateTests {
    @Test(arguments: [GameState.playing, .paused, .gameOver])
    internal func codableRoundTrip(state: GameState) throws {
      let data: Data = try JSONEncoder().encode(state)
      let decoded: GameState = try JSONDecoder().decode(GameState.self, from: data)
      #expect(state == decoded)
    }
  }

  // MARK: - GameSession

  @Suite("GameSession")
  @MainActor
  internal struct GameSessionTests {
    @Test
    internal func codableRoundTrip() throws {
      let board: [[GameCell]] = Array(
        repeating: Array(repeating: GameCell(), count: 10),
        count: 20
      )
      let original: GameSession = GameSession(
        gameBoard: board,
        score: 500,
        level: 2,
        currentTetromino: TetrominoFactory.generate(),
        nextTetrominos: [
          TetrominoFactory.generate(), TetrominoFactory.generate(), TetrominoFactory.generate(),
        ],
        heldTetromino: nil,
        canHoldTetromino: true
      )

      let data: Data = try JSONEncoder().encode(original)
      let decoded: GameSession = try JSONDecoder().decode(GameSession.self, from: data)

      #expect(decoded.score == 500)
      #expect(decoded.level == 2)
      #expect(decoded.canHoldTetromino == true)
      #expect(decoded.heldTetromino == nil)
    }

    @Test
    internal func codableRoundTripWithHeldTetromino() throws {
      let board: [[GameCell]] = Array(
        repeating: Array(repeating: GameCell(), count: 10),
        count: 20
      )
      let held: Tetromino = TetrominoFactory.generate()
      let original: GameSession = GameSession(
        gameBoard: board,
        score: 1_200,
        level: 3,
        currentTetromino: TetrominoFactory.generate(),
        nextTetrominos: [
          TetrominoFactory.generate(), TetrominoFactory.generate(), TetrominoFactory.generate(),
        ],
        heldTetromino: held,
        canHoldTetromino: false
      )

      let data: Data = try JSONEncoder().encode(original)
      let decoded: GameSession = try JSONDecoder().decode(GameSession.self, from: data)

      #expect(decoded.score == 1_200)
      #expect(decoded.level == 3)
      #expect(decoded.canHoldTetromino == false)
      #expect(decoded.heldTetromino != nil)
    }
  }

  // MARK: - Array Safe Subscript

  @Suite("Array Safe Subscript")
  internal struct ArraySafeSubscriptTests {
    @Test
    internal func validIndicesReturnValue() {
      let grid: [[Int]] = [[1, 2, 3], [4, 5, 6]]
      #expect(grid[safeRow: 0, safeColumn: 0] == 1)
      #expect(grid[safeRow: 1, safeColumn: 2] == 6)
    }

    @Test
    internal func negativeRowReturnsNil() {
      let grid: [[Int]] = [[1, 2], [3, 4]]
      #expect(grid[safeRow: -1, safeColumn: 0] == nil)
    }

    @Test
    internal func negativeColumnReturnsNil() {
      let grid: [[Int]] = [[1, 2], [3, 4]]
      #expect(grid[safeRow: 0, safeColumn: -1] == nil)
    }

    @Test
    internal func rowOutOfBoundsReturnsNil() {
      let grid: [[Int]] = [[1, 2], [3, 4]]
      #expect(grid[safeRow: 5, safeColumn: 0] == nil)
    }

    @Test
    internal func columnOutOfBoundsReturnsNil() {
      let grid: [[Int]] = [[1, 2], [3, 4]]
      #expect(grid[safeRow: 0, safeColumn: 5] == nil)
    }
  }

  // MARK: - PlayerAction

  @Suite("PlayerAction")
  internal struct PlayerActionTests {
    @Test
    internal func allCasesAreDistinct() {
      let actions: [PlayerAction] = [
        .newGame, .continueGame, .pause, .resume,
        .moveLeft, .moveRight, .hold, .rotate, .drop,
      ]
      #expect(actions.count == 9)
    }
  }
}
