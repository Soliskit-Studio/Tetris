//
//  TetrominoFactory.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

private let twoCellKickOffset: Int = 2
private let initialSpawnColumn: Int = 3
private let oPieceInitialSpawnColumn: Int = 4

@MainActor
internal enum TetrominoFactory {
  /// Draws from one shuffled set at a time. Each new bag starts empty.
  @MainActor
  internal struct Bag {
    private var pieces: [Tetromino] = []

    internal mutating func draw() -> Tetromino {
      if pieces.isEmpty {
        pieces = TetrominoFactory.allPieces().shuffled()
      }
      return pieces.removeFirst()
    }
  }

  // MARK: - SRS Wall Kick Data
  // Offsets are Position(row, column) where +row = down, +col = right.
  // Derived from the SRS spec: (x, y) with +x = right, +y = up → Position(row: -y, column: x).

  /// JLSTZ wall kick offsets for clockwise rotation from each state.
  private static let jlstzWallKicks: [[Position]] = [
    // 0→R
    [
      Position(row: 0, column: 0), Position(row: 0, column: -1), Position(row: -1, column: -1),
      Position(row: twoCellKickOffset, column: 0), Position(row: twoCellKickOffset, column: -1),
    ],
    // R→2
    [
      Position(row: 0, column: 0), Position(row: 0, column: 1), Position(row: 1, column: 1),
      Position(row: -twoCellKickOffset, column: 0), Position(row: -twoCellKickOffset, column: 1),
    ],
    // 2→L
    [
      Position(row: 0, column: 0), Position(row: 0, column: 1), Position(row: -1, column: 1),
      Position(row: twoCellKickOffset, column: 0), Position(row: twoCellKickOffset, column: 1),
    ],
    // L→0
    [
      Position(row: 0, column: 0), Position(row: 0, column: -1), Position(row: 1, column: -1),
      Position(row: -twoCellKickOffset, column: 0), Position(row: -twoCellKickOffset, column: -1),
    ],
  ]

  /// I-piece wall kick offsets for clockwise rotation from each state.
  private static let iWallKicks: [[Position]] = [
    // 0→R
    [
      Position(row: 0, column: 0), Position(row: 0, column: -twoCellKickOffset),
      Position(row: 0, column: 1),
      Position(row: 1, column: -twoCellKickOffset), Position(row: -twoCellKickOffset, column: 1),
    ],
    // R→2
    [
      Position(row: 0, column: 0), Position(row: 0, column: -1),
      Position(row: 0, column: twoCellKickOffset),
      Position(row: -twoCellKickOffset, column: -1), Position(row: 1, column: twoCellKickOffset),
    ],
    // 2→L
    [
      Position(row: 0, column: 0), Position(row: 0, column: twoCellKickOffset),
      Position(row: 0, column: -1),
      Position(row: -1, column: twoCellKickOffset), Position(row: twoCellKickOffset, column: -1),
    ],
    // L→0
    [
      Position(row: 0, column: 0), Position(row: 0, column: 1),
      Position(row: 0, column: -twoCellKickOffset),
      Position(row: twoCellKickOffset, column: 1), Position(row: -1, column: -twoCellKickOffset),
    ],
  ]

  /// Any one piece, for previews and tests. Games draw from their own bag.
  internal static func generate() -> Tetromino {
    var bag: Bag = Bag()
    return bag.draw()
  }

  /// The seven built-in pieces, in the order I, O, T, S, Z, J, L.
  internal static func allPieces() -> [Tetromino] {
    [iPiece(), oPiece(), tPiece(), sPiece(), zPiece(), jPiece(), lPiece()]
  }

  /// Whether a piece is one of the built-in pieces, shown in one of its own rotations.
  internal static func isBuiltIn(_ tetromino: Tetromino) -> Bool {
    guard tetromino.rotations.indices.contains(tetromino.rotationState),
      tetromino.shape == tetromino.rotations[tetromino.rotationState]
    else {
      return false
    }
    return allPieces().contains { piece in
      piece.rotations == tetromino.rotations && piece.wallKickData == tetromino.wallKickData
    }
  }

  private static func iPiece() -> Tetromino {
    // I Shape — 4 rotation states
    Tetromino(
      shape: [
        [false, false, false, false], [true, true, true, true], [false, false, false, false],
        [false, false, false, false],
      ],
      color: CustomColor(from: .cyan),
      position: Position(row: 0, column: initialSpawnColumn),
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
      position: Position(row: 0, column: oPieceInitialSpawnColumn),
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
      position: Position(row: 0, column: initialSpawnColumn),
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
      position: Position(row: 0, column: initialSpawnColumn),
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
      position: Position(row: 0, column: initialSpawnColumn),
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
      position: Position(row: 0, column: initialSpawnColumn),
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
      position: Position(row: 0, column: initialSpawnColumn),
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
