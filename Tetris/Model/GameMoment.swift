//
//  GameMoment.swift
//  Tetris
//
//  Created by David Solis on 12/31/26.
//

import Foundation

/// Something in play that the player can feel on a game controller.
internal enum GameMoment: Equatable, Sendable {
  /// A piece locked and filled this many rows, from one to four.
  case clearedRows(Int)
  /// The game ended.
  case gameOver
  /// A piece was dropped straight into place.
  case hardDrop
  /// A piece came to rest and locked by itself.
  case lock
}
