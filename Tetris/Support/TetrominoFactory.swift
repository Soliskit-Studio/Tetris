//
//  TetrominoFactory.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

@MainActor
internal enum TetrominoFactory {

  private static var bag: [Tetromino] = []

  // MARK: - SRS Wall Kick Data
  // Offsets are Position(row, column) where +row = down, +col = right.
  // Derived from the SRS spec: (x, y) with +x = right, +y = up → Position(row: -y, column: x).

  /// JLSTZ wall kick offsets for clockwise rotation from each state.
  private static let jlstzWallKicks: [[Position]] = [
    // 0→R
    [
      Position(row: 0, column: 0), Position(row: 0, column: -1), Position(row: -1, column: -1),
      Position(row: 2, column: 0), Position(row: 2, column: -1),
    ],
    // R→2
    [
      Position(row: 0, column: 0), Position(row: 0, column: 1), Position(row: 1, column: 1),
      Position(row: -2, column: 0), Position(row: -2, column: 1),
    ],
    // 2→L
    [
      Position(row: 0, column: 0), Position(row: 0, column: 1), Position(row: -1, column: 1),
      Position(row: 2, column: 0), Position(row: 2, column: 1),
    ],
    // L→0
    [
      Position(row: 0, column: 0), Position(row: 0, column: -1), Position(row: 1, column: -1),
      Position(row: -2, column: 0), Position(row: -2, column: -1),
    ],
  ]

  /// I-piece wall kick offsets for clockwise rotation from each state.
  private static let iWallKicks: [[Position]] = [
    // 0→R
    [
      Position(row: 0, column: 0), Position(row: 0, column: -2), Position(row: 0, column: 1),
      Position(row: 1, column: -2), Position(row: -2, column: 1),
    ],
    // R→2
    [
      Position(row: 0, column: 0), Position(row: 0, column: -1), Position(row: 0, column: 2),
      Position(row: -2, column: -1), Position(row: 1, column: 2),
    ],
    // 2→L
    [
      Position(row: 0, column: 0), Position(row: 0, column: 2), Position(row: 0, column: -1),
      Position(row: -1, column: 2), Position(row: 2, column: -1),
    ],
    // L→0
    [
      Position(row: 0, column: 0), Position(row: 0, column: 1), Position(row: 0, column: -2),
      Position(row: 2, column: 1), Position(row: -1, column: -2),
    ],
  ]

  internal static func generate() -> Tetromino {
    if bag.isEmpty {
      bag = allPieces().shuffled()
    }
    return bag.removeFirst()
  }

  private static func allPieces() -> [Tetromino] {
    [iPiece(), oPiece(), tPiece(), sPiece(), zPiece(), jPiece(), lPiece()]
  }

  private static func iPiece() -> Tetromino {
    // I Shape — 4 rotation states
    Tetromino(
      shape: [
        [false, false, false, false], [true, true, true, true], [false, false, false, false],
        [false, false, false, false],
      ],
      color: CustomColor(from: .cyan),
      position: Position(row: 0, column: 3),
      rotations: [
        [
          [false, false, false, false], [true, true, true, true], [false, false, false, false],
          [false, false, false, false],
        ],
        [
          [false, false, true, false], [false, false, true, false], [false, false, true, false],
          [false, false, true, false],
        ],
        [
          [false, false, false, false], [false, false, false, false], [true, true, true, true],
          [false, false, false, false],
        ],
        [
          [false, true, false, false], [false, true, false, false], [false, true, false, false],
          [false, true, false, false],
        ],
      ],
      wallKickData: iWallKicks
    )
  }

  private static func oPiece() -> Tetromino {
    // O Shape
    Tetromino(
      shape: [[true, true], [true, true]],
      color: CustomColor(from: .yellow),
      position: Position(row: 0, column: 4),
      rotations: [
        [[true, true], [true, true]]
      ],
      wallKickData: [
        [Position(row: 0, column: 0)]
      ]
    )
  }

  private static func tPiece() -> Tetromino {
    // T Shape
    Tetromino(
      shape: [[false, true, false], [true, true, true], [false, false, false]],
      color: CustomColor(from: .purple),
      position: Position(row: 0, column: 3),
      rotations: [
        [[false, true, false], [true, true, true], [false, false, false]],
        [[false, true, false], [false, true, true], [false, true, false]],
        [[false, false, false], [true, true, true], [false, true, false]],
        [[false, true, false], [true, true, false], [false, true, false]],
      ],
      wallKickData: jlstzWallKicks
    )
  }

  private static func sPiece() -> Tetromino {
    // S Shape
    Tetromino(
      shape: [[false, true, true], [true, true, false], [false, false, false]],
      color: CustomColor(from: .green),
      position: Position(row: 0, column: 3),
      rotations: [
        [[false, true, true], [true, true, false], [false, false, false]],
        [[false, true, false], [false, true, true], [false, false, true]],
        [[false, false, false], [false, true, true], [true, true, false]],
        [[true, false, false], [true, true, false], [false, true, false]],
      ],
      wallKickData: jlstzWallKicks
    )
  }

  private static func zPiece() -> Tetromino {
    // Z Shape
    Tetromino(
      shape: [[true, true, false], [false, true, true], [false, false, false]],
      color: CustomColor(from: .red),
      position: Position(row: 0, column: 3),
      rotations: [
        [[true, true, false], [false, true, true], [false, false, false]],
        [[false, false, true], [false, true, true], [false, true, false]],
        [[false, false, false], [true, true, false], [false, true, true]],
        [[false, true, false], [true, true, false], [true, false, false]],
      ],
      wallKickData: jlstzWallKicks
    )
  }

  private static func jPiece() -> Tetromino {
    // J Shape
    Tetromino(
      shape: [[true, false, false], [true, true, true], [false, false, false]],
      color: CustomColor(from: .blue),
      position: Position(row: 0, column: 3),
      rotations: [
        [[true, false, false], [true, true, true], [false, false, false]],
        [[false, true, true], [false, true, false], [false, true, false]],
        [[false, false, false], [true, true, true], [false, false, true]],
        [[false, true, false], [false, true, false], [true, true, false]],
      ],
      wallKickData: jlstzWallKicks
    )
  }

  private static func lPiece() -> Tetromino {
    // L Shape
    Tetromino(
      shape: [[false, false, true], [true, true, true], [false, false, false]],
      color: CustomColor(from: .orange),
      position: Position(row: 0, column: 3),
      rotations: [
        [[false, false, true], [true, true, true], [false, false, false]],
        [[false, true, false], [false, true, false], [false, true, true]],
        [[false, false, false], [true, true, true], [true, false, false]],
        [[true, true, false], [false, true, false], [false, true, false]],
      ],
      wallKickData: jlstzWallKicks
    )
  }
}
