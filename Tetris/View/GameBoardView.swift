//
//  GameBoardView.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

internal struct GameBoardView: View {
  private let rows: Int = 20
  private let columns: Int = 10
  internal var gameManager: GameManager
  /// Fractional horizontal drag offset in points, applied visually to the active piece.
  internal var horizontalDragOffset: CGFloat = 0

  internal var body: some View {
    GeometryReader { geometry in
      let blockSize: CGFloat = calculateBlockSize(from: geometry.size)
      let boardDimensions: CGSize = calculateBoardDimensions(blockSize: blockSize)
      ZStack {
        GridLinesView(
          columns: columns,
          rows: rows,
          blockSize: blockSize,
          boardWidth: boardDimensions.width,
          boardHeight: boardDimensions.height
        )

        filledCells(blockSize: blockSize)

        ghostPiece(blockSize: blockSize)

        activePiece(blockSize: blockSize, boardDimensions: boardDimensions)
      }
    }
  }

  private func filledCells(blockSize: CGFloat) -> some View {
    ForEach(0..<rows, id: \.self) { row in
      ForEach(0..<columns, id: \.self) { column in
        if let cell = gameManager.gameBoard[safeRow: row, safeColumn: column], cell.isFilled {
          RoundedRectangle(cornerRadius: 3)
            .fill(cell.color?.value ?? .clear)
            .frame(width: blockSize - 1, height: blockSize - 1)
            .position(
              x: blockSize * CGFloat(column) + blockSize / 2,
              y: blockSize * CGFloat(row) + blockSize / 2
            )
        }
      }
    }
  }

  @ViewBuilder
  private func ghostPiece(blockSize: CGFloat) -> some View {
    // Ghost piece
    let ghostCells: [(row: Int, col: Int)] = gameManager.ghostCells()
    let ghostColor: Color = gameManager.currentTetromino.color.value
    ForEach(0..<ghostCells.count, id: \.self) { index in
      let cell: (row: Int, col: Int) = ghostCells[index]
      RoundedRectangle(cornerRadius: 3)
        .stroke(ghostColor.opacity(0.5), lineWidth: 1.5)
        .frame(width: blockSize - 1, height: blockSize - 1)
        .position(
          x: blockSize * CGFloat(cell.col) + blockSize / 2,
          y: blockSize * CGFloat(cell.row) + blockSize / 2
        )
    }
  }

  @ViewBuilder
  private func activePiece(blockSize: CGFloat, boardDimensions: CGSize) -> some View {
    let tetromino: Tetromino = gameManager.currentTetromino
    ForEach(0..<tetromino.shape.count, id: \.self) { row in
      ForEach(0..<tetromino.shape[row].count, id: \.self) { column in
        if tetromino.shape[row][column] {
          let tetrominoColumn: CGFloat = CGFloat(tetromino.position.column + column)
          let tetrominoRow: CGFloat = CGFloat(tetromino.position.row + row)

          let columnInside: Bool = tetrominoColumn >= 0 && tetrominoColumn < CGFloat(columns)
          let rowInside: Bool = tetrominoRow >= 0 && tetrominoRow < CGFloat(rows)

          if columnInside, rowInside {
            RoundedRectangle(cornerRadius: 3)
              .fill(tetromino.color.value)
              .frame(width: blockSize - 1, height: blockSize - 1)
              .position(
                x: blockSize * tetrominoColumn + blockSize / 2 + horizontalDragOffset,
                y: blockSize * tetrominoRow + blockSize / 2
              )
              .animation(
                .interpolatingSpring(duration: 0.12, bounce: 0),
                value: tetromino.position.row
              )
          }
        }
      }
    }
    .frame(width: boardDimensions.width, height: boardDimensions.height)
  }

  private func calculateBlockSize(from size: CGSize) -> CGFloat {
    min(size.width / CGFloat(columns), size.height / CGFloat(rows))
  }

  private func calculateBoardDimensions(blockSize: CGFloat) -> CGSize {
    CGSize(width: blockSize * CGFloat(columns), height: blockSize * CGFloat(rows))
  }
}
