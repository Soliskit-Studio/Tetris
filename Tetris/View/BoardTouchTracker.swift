//
//  BoardTouchTracker.swift
//  Tetris
//
//  Created by David Solis on 12/8/26.
//

import Foundation

/// Tracks the one touch a board gesture is listening to, so a press held
/// still can hard drop and a quick lift can rotate. Mirrors the web game's
/// touch rules: a press held within the tap wobble for the long-press
/// duration drops the piece it started on; moving past the wobble, a second
/// finger, a resize or a pause spoils the press, and the lift after a drop
/// is not a tap. Once the falling piece changes, the rest of a drag does nothing.
internal struct BoardTouchTracker: Sendable {
  /// The piece the touch started on. A touch only ever controls that piece.
  private var pieceID: UUID?

  /// Where the touch started. The system can cancel a touch without reporting
  /// its end, so a different start is what marks the next touch.
  private var start: CGPoint?

  /// The press already fired its hard drop, so the lift is not a tap.
  internal private(set) var dropped: Bool = false

  /// The press moved past the tap wobble or was canceled, so it can neither
  /// drop nor rotate.
  internal private(set) var spoiled: Bool = false

  /// Whether a touch is being tracked.
  internal var isTracking: Bool {
    pieceID != nil
  }

  /// Whether a gesture with this start is a touch that isn't tracked yet.
  internal func isNewTouch(from start: CGPoint) -> Bool {
    !isTracking || self.start != start
  }

  /// Starts tracking a touch on the given piece.
  internal mutating func begin(pieceID: UUID, from start: CGPoint) {
    self.pieceID = pieceID
    self.start = start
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
  internal func controls(currentPieceID: UUID) -> Bool {
    pieceID == currentPieceID
  }

  /// Whether the held press should hard drop now: unspoiled, not yet dropped
  /// and the piece it started on is still the falling one.
  internal func shouldDrop(currentPieceID: UUID) -> Bool {
    !spoiled && !dropped && pieceID == currentPieceID
  }

  /// Records that the press fired its hard drop.
  internal mutating func noteDrop() {
    dropped = true
  }

  /// Whether the lift counts as a tap that rotates: unspoiled, no drop fired
  /// and the piece is still the one the touch started on.
  internal func liftIsTap(currentPieceID: UUID) -> Bool {
    !spoiled && !dropped && pieceID == currentPieceID
  }

  /// Stops tracking the touch.
  internal mutating func end() {
    pieceID = nil
    start = nil
    dropped = false
    spoiled = false
  }
}
