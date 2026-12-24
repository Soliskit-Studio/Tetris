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
  private let elsewhere: CGPoint = CGPoint(x: 1, y: 1)

  @Test
  internal func aStillPressDrops() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    #expect(tracker.shouldDrop(currentPieceID: pieceA))
  }

  @Test
  internal func aSpoiledPressDoesNotDrop() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    tracker.spoil()
    #expect(!tracker.shouldDrop(currentPieceID: pieceA))
  }

  @Test
  internal func aNewPieceStopsTheDrop() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    #expect(!tracker.shouldDrop(currentPieceID: pieceB))
  }

  @Test
  internal func aDragKeepsItsPieceAfterTheTapIsSpoiled() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    tracker.spoil()
    #expect(tracker.controls(currentPieceID: pieceA))
  }

  @Test
  internal func aNewPieceStopsTheDrag() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    #expect(!tracker.controls(currentPieceID: pieceB))
  }

  @Test
  internal func theSameTouchIsNotANewOne() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    #expect(tracker.isNewTouch(from: .zero))
    tracker.begin(pieceID: pieceA, from: .zero)
    #expect(!tracker.isNewTouch(from: .zero))
  }

  @Test
  internal func aTouchAfterACanceledOneControlsTheNewPiece() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    #expect(tracker.isNewTouch(from: elsewhere))
    tracker.begin(pieceID: pieceB, from: elsewhere)
    #expect(!tracker.isNewTouch(from: elsewhere))
    #expect(tracker.controls(currentPieceID: pieceB))
  }

  @Test
  internal func aDropFiresOnlyOnce() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    tracker.noteDrop()
    #expect(!tracker.shouldDrop(currentPieceID: pieceA))
  }

  @Test
  internal func aQuickLiftRotates() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    #expect(tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func theLiftAfterADropIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    tracker.noteDrop()
    #expect(!tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func theLiftAfterASpoiledPressIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    tracker.spoil()
    #expect(!tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func theLiftAfterThePieceChangedIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    #expect(!tracker.liftIsTap(currentPieceID: pieceB))
  }

  @Test
  internal func anEndedTouchTracksNothing() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    tracker.end()
    #expect(!tracker.isTracking)
    #expect(tracker.isNewTouch(from: .zero))
    #expect(!tracker.controls(currentPieceID: pieceA))
    #expect(!tracker.shouldDrop(currentPieceID: pieceA))
    #expect(!tracker.liftIsTap(currentPieceID: pieceA))
  }

  @Test
  internal func aFreshTouchStartsClean() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(pieceID: pieceA, from: .zero)
    tracker.noteDrop()
    tracker.spoil()
    tracker.begin(pieceID: pieceB, from: .zero)
    #expect(tracker.shouldDrop(currentPieceID: pieceB))
    #expect(tracker.liftIsTap(currentPieceID: pieceB))
  }
}
