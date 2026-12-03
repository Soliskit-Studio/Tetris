//
//  GridLinesView.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

private let gridLineOpacity: Double = 0.15
private let gridLineWidth: CGFloat = 0.5

internal struct GridLinesView: View {
  internal let columns: Int
  internal let rows: Int
  internal let blockSize: CGFloat
  internal let boardWidth: CGFloat
  internal let boardHeight: CGFloat

  internal var body: some View {
    Path { path in
      for column in 1..<columns {
        let xPosition: CGFloat = blockSize * CGFloat(column)
        path.move(to: CGPoint(x: xPosition, y: 0))
        path.addLine(to: CGPoint(x: xPosition, y: boardHeight))
      }
      for row in 1..<rows {
        let yPosition: CGFloat = blockSize * CGFloat(row)
        path.move(to: CGPoint(x: 0, y: yPosition))
        path.addLine(to: CGPoint(x: boardWidth, y: yPosition))
      }
    }
    .stroke(Color.white.opacity(gridLineOpacity), lineWidth: gridLineWidth)
  }
}
