//
//  GameSession.swift
//  Tetris
//
//  Created by David Solis on 3/24/24.
//

import Foundation

internal struct GameSession: Codable, Sendable {
  internal var gameBoard: [[GameCell]]
  internal var score: Int
  internal var level: Int
  internal var currentTetromino: Tetromino
  internal var nextTetrominos: [Tetromino]
  internal var heldTetromino: Tetromino?
  internal var canHoldTetromino: Bool
}
