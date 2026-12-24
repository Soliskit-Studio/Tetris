//
//  BoardTouchTracker.swift
//  Tetris
//
//  Created by David Solis on 12/8/26.
//

import SwiftUI

/// Tracks the one touch a board gesture is listening to, so a press held
/// still can hard drop and a quick lift can rotate. Mirrors the web game's
/// touch rules: a press held within the tap wobble for the long-press
/// duration drops the piece it started on; moving past the wobble, a second
/// finger, a resize or a pause spoils the press, and the lift after a drop
/// is not a tap. Once the falling piece changes, the rest of a drag does nothing.
internal struct BoardTouchTracker: Sendable {
  /// The turn the touch started on, even if the same piece comes back from hold.
  private var turn: UInt64?

  /// The press already fired its hard drop, so the lift is not a tap.
  internal private(set) var dropped: Bool = false

  /// The press moved past the tap wobble or was canceled, so it can neither
  /// drop nor rotate.
  internal private(set) var spoiled: Bool = false

  /// Starts tracking a touch on the current falling piece's turn.
  internal mutating func begin(turn: UInt64) {
    self.turn = turn
    dropped = false
    spoiled = false
  }

  /// Marks the press as no longer able to drop or rotate. The touch keeps
  /// being tracked, so the rest of the drag can still move the piece.
  internal mutating func spoil() {
    spoiled = true
  }

  /// Whether a drag can still move the falling piece: only the piece the touch
  /// started on, not the one that follows a lock, a drop or a hold.
  internal func controls(currentTurn: UInt64) -> Bool {
    turn == currentTurn
  }

  /// Whether the held press should hard drop now: unspoiled, not yet dropped
  /// and the piece it started on is still the falling one.
  internal func shouldDrop(currentTurn: UInt64) -> Bool {
    !spoiled && !dropped && turn == currentTurn
  }

  /// Records that the press fired its hard drop.
  internal mutating func noteDrop() {
    dropped = true
  }

  /// Whether the lift counts as a tap that rotates: unspoiled, no drop fired
  /// and the piece is still the one the touch started on.
  internal func liftIsTap(currentTurn: UInt64) -> Bool {
    !spoiled && !dropped && turn == currentTurn
  }

  /// Ends the touch for either terminal phase. Only a successful short lift rotates.
  internal mutating func finish(
    phase: SpatialEventCollection.Event.Phase,
    currentTurn: UInt64,
    withinWobble: Bool
  ) -> Bool {
    let rotates: Bool =
      phase == .ended && withinWobble && liftIsTap(currentTurn: currentTurn)
    turn = nil
    dropped = false
    spoiled = false
    return rotates
  }
}
