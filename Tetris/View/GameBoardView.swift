//
//  GameBoardView.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

private let blockCornerRadius: CGFloat = 3
private let centeringDivisor: CGFloat = 2
private let ghostOpacity: Double = 0.5
private let ghostLineWidth: CGFloat = 1.5
private let springDuration: Double = 0.12

internal struct GameBoardView: View {
  internal var gameManager: GameManager
  private var rows: Int { gameManager.rows }
  private var columns: Int { gameManager.columns }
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
          RoundedRectangle(cornerRadius: blockCornerRadius)
            .fill(cell.color?.value ?? .clear)
            .frame(width: blockSize - 1, height: blockSize - 1)
            .position(
              x: blockSize * CGFloat(column) + blockSize / centeringDivisor,
              y: blockSize * CGFloat(row) + blockSize / centeringDivisor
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
      RoundedRectangle(cornerRadius: blockCornerRadius)
        .stroke(ghostColor.opacity(ghostOpacity), lineWidth: ghostLineWidth)
        .frame(width: blockSize - 1, height: blockSize - 1)
        .position(
          x: blockSize * CGFloat(cell.col) + blockSize / centeringDivisor,
          y: blockSize * CGFloat(cell.row) + blockSize / centeringDivisor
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
            RoundedRectangle(cornerRadius: blockCornerRadius)
              .fill(tetromino.color.value)
              .frame(width: blockSize - 1, height: blockSize - 1)
              .position(
                x: blockSize * tetrominoColumn + blockSize / centeringDivisor
                  + horizontalDragOffset,
                y: blockSize * tetrominoRow + blockSize / centeringDivisor
              )
              .animation(
                .interpolatingSpring(duration: springDuration, bounce: 0),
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
