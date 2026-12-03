//
//  Tetromino.swift
//  Tetris
//
//  Created by David Solis on 3/20/24.
//

import SwiftUI

/// Represents a Tetromino, the game pieces used in Tetris.
///
/// A Tetromino has a specific shape, color, position on the game board, and can be rotated.
internal struct Tetromino: Identifiable, Equatable, Codable, Sendable {
  /// A unique identifier for each Tetromino instance.
  internal var id: UUID = UUID()
  /// The 2D array representing the Tetromino's shape, where `true` indicates a block is present.
  internal var shape: [[Bool]]
  /// The color of the Tetromino.
  internal var color: CustomColor
  /// The current position of the Tetromino on the game board.
  internal var position: Position
  /// An array of shapes representing all rotation states of the Tetromino.
  internal var rotations: [[[Bool]]]
  /// The index of the current rotation in the `rotations` array.
  internal var rotationState: Int = 0
  /// Data used for wall kicks when rotating near walls or other blocks.
  internal var wallKickData: [[Position]]

  /// Checks if the Tetromino fits within the given game board without overlapping filled cells.
  ///
  /// - Parameter gameBoard: A 2D array representing the game board, where each cell contains a `GameCell`.
  /// - Returns: A Boolean value indicating whether the Tetromino fits within the game board.
  internal func fitsWithin(gameBoard: [[GameCell]]) -> Bool {
    !shape.enumerated().contains { rowIndex, row in
      row.enumerated().contains { columnIndex, block in
        guard block else {
          return false
        }
        let boardX: Int = position.column + columnIndex
        let boardY: Int = position.row + rowIndex
        guard let cell = gameBoard[safeRow: boardY, safeColumn: boardX] else {
          return true
        }
        return cell.isFilled
      }
    }
  }

  /// Rotates the Tetromino, attempting clockwise rotation first, then counter-clockwise if necessary.
  ///
  /// The method first tries to rotate the Tetromino clockwise. If the clockwise rotation doesn't fit,
  /// it attempts a counter-clockwise rotation. Wall kick data is used to test possible positions for each rotation.
  ///
  /// - Parameter gameBoard: A 2D array representing the game board to check for fit during rotation.
  internal mutating func rotate(gameBoard: [[GameCell]]) {
    let clockwiseRotationState: Int = (rotationState + 1) % rotations.count
    let clockwiseShape: [[Bool]] = rotations[clockwiseRotationState]
    let clockwiseTestPositions: [Position] = wallKickData[rotationState].map { kick in
      Position(row: position.row + kick.row, column: position.column + kick.column)
    }
    if let validClockwisePosition = clockwiseTestPositions.first(where: { testPosition in
      Self(
        shape: clockwiseShape,
        color: color,
        position: testPosition,
        rotations: rotations,
        wallKickData: wallKickData
      )
      .fitsWithin(gameBoard: gameBoard)
    }) {
      shape = clockwiseShape
      rotationState = clockwiseRotationState
      position = validClockwisePosition
      return
    }

    let counterClockwiseRotationState: Int = (rotationState - 1 + rotations.count) % rotations.count
    let counterClockwiseShape: [[Bool]] = rotations[counterClockwiseRotationState]
    let counterClockwiseKicks: [Position] = wallKickData[counterClockwiseRotationState]
    let counterClockwiseTestPositions: [Position] = counterClockwiseKicks.map { kick in
      Position(row: position.row - kick.row, column: position.column - kick.column)
    }

    if let validCounterPosition = counterClockwiseTestPositions.first(where: { testPosition in
      Self(
        shape: counterClockwiseShape,
        color: color,
        position: testPosition,
        rotations: rotations,
        wallKickData: wallKickData
      )
      .fitsWithin(gameBoard: gameBoard)
    }) {
      shape = counterClockwiseShape
      rotationState = counterClockwiseRotationState
      position = validCounterPosition
    }
  }
}
