//
//  BoardTouchTrackerTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/8/26.
//

import SwiftUI
import Testing

@testable import Tetris

@Suite("Board Touch Tracker")
internal struct BoardTouchTrackerTests {
  private let turnA: UInt64 = 1
  private let turnB: UInt64 = 2

  @Test
  internal func aStillPressDrops() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    #expect(tracker.shouldDrop(currentTurn: turnA))
  }

  @Test
  internal func aSpoiledPressDoesNotDrop() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    tracker.spoil()
    #expect(!tracker.shouldDrop(currentTurn: turnA))
  }

  @Test
  internal func aNewPieceStopsTheDrop() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    #expect(!tracker.shouldDrop(currentTurn: turnB))
  }

  @Test
  internal func aDragKeepsItsPieceAfterTheTapIsSpoiled() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    tracker.spoil()
    #expect(tracker.controls(currentTurn: turnA))
  }

  @Test
  internal func aDragCanComeBackToWhereItStarted() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    let still: Bool = tracker.drags(currentTurn: turnA, withinWobble: true)
    let out: Bool = tracker.drags(currentTurn: turnA, withinWobble: false)
    let back: Bool = tracker.drags(currentTurn: turnA, withinWobble: true)
    let nextPiece: Bool = tracker.drags(currentTurn: turnB, withinWobble: true)
    #expect(!still)
    #expect(out)
    #expect(back)
    #expect(!nextPiece)
  }

  @Test
  internal func aSpoiledPressThatStaysStillDoesNotDrag() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    tracker.spoil()
    let still: Bool = tracker.drags(currentTurn: turnA, withinWobble: true)
    #expect(!still)
  }

  @Test
  internal func aNewPieceStopsTheDrag() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    #expect(!tracker.controls(currentTurn: turnB))
  }

  @Test(arguments: [false, true])
  internal func cancellationDoesNotRotateAndTheNextTouchStartsClean(spoil: Bool) {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    if spoil { tracker.spoil() }
    let canceledLiftRotates: Bool = tracker.finish(
      phase: .cancelled, currentTurn: turnA, withinWobble: true
    )
    #expect(!canceledLiftRotates)
    #expect(!tracker.shouldDrop(currentTurn: turnA))
    #expect(!tracker.controls(currentTurn: turnA))

    // A fresh event can start on the same piece, at any point, after cancellation.
    tracker.begin(turn: turnA)
    #expect(tracker.controls(currentTurn: turnA))
    #expect(tracker.shouldDrop(currentTurn: turnA))
    let rotates: Bool = tracker.finish(phase: .ended, currentTurn: turnA, withinWobble: true)
    #expect(rotates)
    #expect(!tracker.controls(currentTurn: turnA))
  }

  @Test
  internal func freshContactCanStartInTheCancelledPrimarysBatch() {
    var selection: BoardTouchTracker.ContactSelection<Int> = .init()
    selection.update([(1, .active)])
    #expect(selection.primary == 1)
    selection.update([(1, .cancelled), (2, .active)])
    #expect(selection.primary == 2)
    selection.update([(2, .active)])
    #expect(selection.primary == 2)
  }

  @Test
  internal func overlappingContactDoesNotTakeOverAfterCancellation() {
    var selection: BoardTouchTracker.ContactSelection<Int> = .init()
    selection.update([(1, .active)])
    selection.update([(1, .active), (2, .active)])
    #expect(selection.primary == 1)
    selection.update([(1, .cancelled), (2, .active)])
    #expect(selection.primary == nil)
    selection.update([(2, .active)])
    #expect(selection.primary == nil)
    selection.update([(2, .ended), (3, .active)])
    #expect(selection.primary == 3)
  }

  @Test
  @MainActor
  internal func holdingAndBringingBackTheSamePieceDoesNotReviveTheDrag() throws {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    defer { manager.stopGameLoop() }
    let startingPiece: UUID = manager.currentTetromino.id
    let startingTurn: UInt64 = manager.fallingPieceTurn
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: startingTurn)
    tracker.spoil()

    // Normal movement does not start a new turn.
    manager.handleAction(.moveLeft)
    #expect(manager.fallingPieceTurn == startingTurn)
    #expect(tracker.controls(currentTurn: manager.fallingPieceTurn))

    manager.handleAction(.hold)
    #expect(manager.heldTetromino?.id == startingPiece)
    manager.handleAction(.drop)
    manager.handleAction(.hold)
    #expect(manager.currentTetromino.id == startingPiece)
    #expect(!tracker.controls(currentTurn: manager.fallingPieceTurn))
    #expect(!tracker.shouldDrop(currentTurn: manager.fallingPieceTurn))
    let rotates: Bool = tracker.finish(
      phase: .ended, currentTurn: manager.fallingPieceTurn, withinWobble: true
    )
    #expect(!rotates)
  }

  @Test
  internal func aDropFiresOnlyOnce() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    tracker.noteDrop()
    #expect(!tracker.shouldDrop(currentTurn: turnA))
  }

  @Test
  internal func aQuickLiftRotates() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    #expect(tracker.liftIsTap(currentTurn: turnA))
  }

  @Test
  internal func theLiftAfterADropIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    tracker.noteDrop()
    #expect(!tracker.liftIsTap(currentTurn: turnA))
  }

  @Test
  internal func theLiftAfterASpoiledPressIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    tracker.spoil()
    #expect(!tracker.liftIsTap(currentTurn: turnA))
  }

  @Test
  internal func theLiftAfterThePieceChangedIsNotATap() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    #expect(!tracker.liftIsTap(currentTurn: turnB))
  }

  @Test
  internal func anEndedTouchTracksNothing() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    let rotates: Bool = tracker.finish(phase: .ended, currentTurn: turnA, withinWobble: true)
    #expect(rotates)
    #expect(!tracker.controls(currentTurn: turnA))
    #expect(!tracker.shouldDrop(currentTurn: turnA))
    #expect(!tracker.liftIsTap(currentTurn: turnA))
  }

  @Test
  internal func aFreshTouchStartsClean() {
    var tracker: BoardTouchTracker = BoardTouchTracker()
    tracker.begin(turn: turnA)
    tracker.noteDrop()
    tracker.spoil()
    tracker.begin(turn: turnB)
    #expect(tracker.shouldDrop(currentTurn: turnB))
    #expect(tracker.liftIsTap(currentTurn: turnB))
  }
}
