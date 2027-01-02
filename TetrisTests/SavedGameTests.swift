//
//  SavedGameTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/19/26.
//

import Foundation
import Testing

@testable import Tetris

@Suite("Saved Game")
@MainActor
internal struct SavedGameTests {
  /// Saves a game in progress, changes the saved copy and continues it in a new manager.
  private static func continueSavedGame(
    changedBy change: (inout GameSession) -> Void
  ) throws -> GameManager {
    let manager: GameManager = try TestStore.makeManager()
    manager.handleAction(.newGame)
    manager.handleAction(.pause)
    let saved: Data = try #require(manager.store.data(forKey: "savedGameSession"))
    var session: GameSession = try JSONDecoder().decode(GameSession.self, from: saved)
    change(&session)
    let changed: Data = try JSONEncoder().encode(session)
    manager.store.set(changed, forKey: "savedGameSession")
    let restored: GameManager = GameManager(store: manager.store)
    restored.handleAction(.continueGame)
    return restored
  }

  /// A one-block piece that isn't one of the built-in pieces.
  private static func unknownPiece() -> Tetromino {
    var piece: Tetromino = TetrominoFactory.allPieces()[1]
    piece.shape = [[true]]
    piece.rotations = [[[true]]]
    piece.wallKickData = [[Position(row: 0, column: 0)]]
    return piece
  }

  /// Checks that the manager refused the saved game and kept its own new state.
  private static func expectRefused(_ manager: GameManager) {
    #expect(manager.state == .gameOver)
    #expect(!manager.isSessionSaved)
    #expect(manager.score == 0)
  }

  @Test
  internal func aSavedGameWithItsOwnValuesContinues() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.score = 2_500
      session.level = 3
    }
    #expect(manager.state == .paused)
    #expect(manager.isSessionSaved)
    #expect(manager.score == 2_500)
    #expect(manager.level == 3)
  }

  @Test
  internal func aBoardWithMissingRowsIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.gameBoard.removeLast()
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func aRowWithMissingColumnsIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.gameBoard[0].removeLast()
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func anEmptyQueueOfUpcomingPiecesIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.nextTetrominos.removeAll()
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func aNegativeScoreIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.score = -100
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func aLevelBelowOneIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.level = 0
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func anUnknownCurrentPieceIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.currentTetromino = Self.unknownPiece()
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func anUnknownHeldPieceIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.heldTetromino = Self.unknownPiece()
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func aRotationStateOutOfRangeIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.nextTetrominos[0].rotationState = 9
    }
    Self.expectRefused(manager)
  }

  @Test(arguments: [(20, 4), (0, 10), (-4, 4), (0, -4)])
  internal func aCurrentPieceOutsideTheBoardIsRefused(row: Int, column: Int) throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.currentTetromino = TetrominoFactory.allPieces()[0]
      session.currentTetromino.position = Position(row: row, column: column)
    }
    Self.expectRefused(manager)
  }

  @Test(arguments: [(1, 0, -2), (0, -1, 3)])
  internal func aPaddedPieceAtTheBoardEdgeContinues(rotation: Int, row: Int, column: Int) throws {
    let position: Position = Position(row: row, column: column)
    let manager: GameManager = try Self.continueSavedGame { session in
      var piece: Tetromino = TetrominoFactory.allPieces()[0]
      piece.rotationState = rotation
      piece.shape = piece.rotations[rotation]
      piece.position = position
      session.currentTetromino = piece
    }
    #expect(manager.state == .paused)
    #expect(manager.isSessionSaved)
    #expect(manager.currentTetromino.position == position)
  }

  @Test
  internal func aCurrentPieceThatOverlapsTheBoardIsRefused() throws {
    let manager: GameManager = try Self.continueSavedGame { session in
      session.gameBoard = Array(
        repeating: Array(repeating: GameCell(isFilled: true, color: nil), count: 10),
        count: 20
      )
    }
    Self.expectRefused(manager)
  }

  @Test
  internal func eachWindowKeepsItsOwnSavedGame() throws {
    let store: UserDefaults = try TestStore.makeStore()
    let games: [GameManager] = [GameManager(store: store), GameManager(store: store)]
    var windows: OpenGames = OpenGames()
    for game in games {
      windows.open(game)
    }
    games[0].handleAction(.newGame)
    games[0].score = 400
    games[0].handleAction(.pause)
    windows.open(games[0])
    games[1].handleAction(.newGame)
    #expect(games[0].isSessionSaved)
    #expect(!games[1].isSessionSaved)
    games[1].score = 800
    games[1].handleAction(.pause)

    // The next launch finds both games, in the order the windows open.
    let restored: [GameManager] = [GameManager(store: store), GameManager(store: store)]
    var nextWindows: OpenGames = OpenGames()
    for game in restored {
      nextWindows.open(game)
      game.handleAction(.continueGame)
    }
    #expect(restored.map(\.score) == [400, 800])
    let extra: GameManager = GameManager(store: store)
    nextWindows.open(extra)
    #expect(!extra.isSessionSaved)
  }

  @Test
  internal func aNewWindowFindsTheGameOfAClosedOne() throws {
    let store: UserDefaults = try TestStore.makeStore()
    let games: [GameManager] = [GameManager(store: store), GameManager(store: store)]
    var windows: OpenGames = OpenGames()
    for game in games {
      windows.open(game)
    }
    games[0].handleAction(.newGame)
    games[0].score = 400
    windows.close(games[0])
    #expect(games[0].state == .paused)

    let next: GameManager = GameManager(store: store)
    windows.open(next)
    next.handleAction(.continueGame)
    #expect(next.score == 400)
    #expect(!games[1].isSessionSaved)
  }
}
