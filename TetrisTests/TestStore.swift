//
//  TestStore.swift
//  TetrisTests
//
//  Created by David Solis on 12/8/26.
//

import Foundation
import Testing

@testable import Tetris

/// Builds game managers that save to their own store, never the real one.
@MainActor
internal enum TestStore {
  internal static func makeManager() throws -> GameManager {
    GameManager(store: try makeStore())
  }

  internal static func makeStore() throws -> UserDefaults {
    let suiteName: String = "TetrisTests-\(UUID().uuidString)"
    return try #require(UserDefaults(suiteName: suiteName))
  }

  /// Soft drops the current piece until it rests on something and the lock delay starts.
  internal static func landCurrentPiece(of manager: GameManager) {
    var attempts: Int = 0
    while manager.lockDelayTask == nil, attempts < manager.rows + 1 {
      manager.softDrop()
      attempts += 1
    }
  }

  /// Fills the bottom row except for the columns the piece fills when it lands there.
  internal static func fillBottomRow(of manager: GameManager, leavingRoomFor piece: Tetromino) {
    var landed: Tetromino = piece
    landed.position = manager.ghostTetromino.position
    let bottomRow: Int = manager.rows - 1
    var open: Set<Int> = []
    for (rowIndex, row) in landed.shape.enumerated() {
      for (columnIndex, block) in row.enumerated()
      where block && landed.position.row + rowIndex == bottomRow {
        open.insert(landed.position.column + columnIndex)
      }
    }
    for column in 0..<manager.columns where !open.contains(column) {
      manager.gameBoard[bottomRow][column] = GameCell(isFilled: true, color: nil)
    }
  }

  /// Fills the given rows completely.
  internal static func fill(rows: [Int], of manager: GameManager) {
    for row in rows {
      manager.gameBoard[row] = Array(
        repeating: GameCell(isFilled: true, color: nil),
        count: manager.columns
      )
    }
  }

  /// Counts the filled cells on the board.
  internal static func filledCount(of manager: GameManager) -> Int {
    manager.gameBoard.flatMap(\.self).filter(\.isFilled).count
  }
}
