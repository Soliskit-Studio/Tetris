//
//  TetrominoPreview.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

private let centeringDivisor: CGFloat = 2
private let blockCornerRadius: CGFloat = 3
private let previewCornerRadius: CGFloat = 16

internal struct TetrominoPreview: View {
  private let columns: Int = 6
  private let rows: Int = 6
  internal var tetromino: Tetromino?
  internal var size: CGFloat = 100

  internal var body: some View {
    GeometryReader { geometry in
      let blockSize: CGFloat = min(
        geometry.size.width / CGFloat(columns),
        geometry.size.height / CGFloat(rows)
      )
      let boardWidth: CGFloat = blockSize * CGFloat(columns)
      let boardHeight: CGFloat = blockSize * CGFloat(rows)

      ZStack {
        if let shape = tetromino?.shape, let color = tetromino?.color.value {
          let xOffset: CGFloat =
            (boardWidth - CGFloat(shape[0].count) * blockSize) / centeringDivisor
          let yOffset: CGFloat = (boardHeight - CGFloat(shape.count) * blockSize) / centeringDivisor

          ForEach(0..<shape.count, id: \.self) { row in
            ForEach(0..<shape[row].count, id: \.self) { column in
              if shape[row][column] {
                RoundedRectangle(cornerRadius: blockCornerRadius)
                  .foregroundColor(color)
                  .frame(width: blockSize - 1, height: blockSize - 1)
                  .offset(
                    x: blockSize * CGFloat(column) + xOffset - boardWidth / centeringDivisor
                      + blockSize / centeringDivisor,
                    y: blockSize * CGFloat(row) + yOffset - boardHeight / centeringDivisor
                      + blockSize / centeringDivisor
                  )
              }
            }
          }
        }
      }
      .frame(width: boardWidth, height: boardHeight)
    }
    .frame(width: size, height: size)
    .contentShape(Rectangle())
    .clipped()
    .glassEffect(.regular, in: .rect(cornerRadius: previewCornerRadius))
  }
}

#Preview("Tetronimo Preview") {
  TetrominoPreview(tetromino: TetrominoFactory.generate())
}
