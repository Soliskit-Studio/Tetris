//
//  BoardTouchTrackerTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/8/26.
//

import Foundation
import Testing

@testable import Tetris

@Suite("Board Touch Tracker")
internal struct BoardTouchTrackerTests {
  private let pieceA: UUID = UUID()
  private let pieceB: UUID = UUID()

  @Test
  internal func aStillPressDrops() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    #expect(tracker.shouldDrop(currentPieceID: pieceA))
  }

  @Test
  internal func aSpoiledPressDoesNotDrop() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    tracker.spoil()
    #expect(!tracker.shouldDrop(currentPieceID: pieceA))
  }

  @Test
  internal func aNewPieceStopsTheDrop() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    #expect(!tracker.shouldDrop(currentPieceID: pieceB))
  }

  @Test
  internal func aDropFiresOnlyOnce() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    tracker.noteDrop()
    #expect(!tracker.shouldDrop(currentPieceID: pieceA))
  }

  @Test
  internal func aQuickLiftRotates() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    #expect(tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func theLiftAfterADropIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    tracker.noteDrop()
    #expect(!tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func theLiftAfterASpoiledPressIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    tracker.spoil()
    #expect(!tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func theLiftAfterThePieceChangedIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    #expect(!tracker.liftIsTap(currentPieceID: pieceB))
  }

  @Test
  internal func anEndedTouchTracksNothing() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    tracker.end()
    #expect(!tracker.isTracking)
    #expect(!tracker.shouldDrop(currentPieceID: pieceA))
    #expect(!tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func aFreshTouchStartsClean() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA)
    tracker.noteDrop()
    tracker.spoil()
    tracker.begin(pieceID: pieceB)
    #expect(tracker.shouldDrop(currentPieceID: pieceB))
    #expect(tracker.liftIsTap(currentPieceID: pieceB))
  }
}
