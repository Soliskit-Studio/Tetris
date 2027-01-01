//
//  ControllerRumbleTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/31/26.
//

import Foundation
import Testing

@testable import Tetris

@Suite("Controller Rumble")
@MainActor
internal struct ControllerRumbleTests {
  /// Keeps the moments a controller would feel.
  internal final class RumbleRecorder: ControllerRumble {
    internal private(set) var moments: [GameMoment] = []

    internal private(set) var sources: [ObjectIdentifier?] = []

    override internal func play(_ moment: GameMoment, on source: ObjectIdentifier?) {
      moments.append(moment)
      sources.append(source)
    }

    deinit {
      // Nothing to clean up.
    }
  }

  private static let hardDrop: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: true,
    xAxis: 0,
    yAxis: 0
  )
  private static let rightHeld: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 1,
    yAxis: 0
  )
  private static let menu: ControllerInput = ControllerInput(
    menuPressed: true,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 0,
    yAxis: 0
  )
  private static let rotate: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: true,
    xPressed: false,
    aPressed: false,
    xAxis: 0,
    yAxis: 0
  )
  private static let hold: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: true,
    aPressed: false,
    xAxis: 0,
    yAxis: 0
  )
  private static let holdAndDrop: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: true,
    aPressed: true,
    xAxis: 0,
    yAxis: 0
  )
  private static let menuWhileRightHeld: ControllerInput = ControllerInput(
    menuPressed: true,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 1,
    yAxis: 0
  )
  private static let atRest: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 0.2,
    yAxis: -0.2
  )

  /// A new game that locks a resting piece at once, and what it reports.
  private static func makeGame() throws -> (game: GameManager, felt: RumbleRecorder) {
    let game: GameManager = GameManager(store: try TestStore.makeStore()) { _ in
      await Task.yield()
    }
    let felt: RumbleRecorder = RumbleRecorder()
    game.handleAction(.newGame)
    game.onMoment = { moment in felt.play(moment, on: nil) }
    return (game, felt)
  }

  // MARK: - What the game reports

  @Test
  internal func aHardDropIsFelt() throws {
    let (game, felt): (GameManager, RumbleRecorder) = try Self.makeGame()
    game.hardDrop()
    #expect(felt.moments == [.hardDrop])
  }

  @Test
  internal func aPieceThatSettlesIsFelt() async throws {
    let (game, felt): (GameManager, RumbleRecorder) = try Self.makeGame()
    TestStore.landCurrentPiece(of: game)
    await game.lockDelayTask?.value
    #expect(felt.moments == [.lock])
  }

  @Test(arguments: 1...4)
  internal func clearedRowsAreFeltInPlaceOfTheLanding(rowCount: Int) throws {
    let (game, felt): (GameManager, RumbleRecorder) = try Self.makeGame()
    TestStore.fill(rows: Array((game.rows - rowCount)..<game.rows), of: game)
    game.hardDrop()
    #expect(felt.moments == [.clearedRows(rowCount)])
  }

  @Test
  internal func gameOverIsFeltInPlaceOfTheLanding() throws {
    let (game, felt): (GameManager, RumbleRecorder) = try Self.makeGame()
    for row in 0..<2 {
      for column in 1..<game.columns {
        game.gameBoard[row][column] = GameCell(isFilled: true, color: nil)
      }
    }
    game.hardDrop()
    #expect(game.state == .gameOver)
    #expect(felt.moments == [.gameOver])
  }

  @Test(arguments: [false, true])
  internal func aHoldThatEndsTheGameIsFelt(hasHeldPiece: Bool) throws {
    let (game, felt): (GameManager, RumbleRecorder) = try Self.makeGame()
    if hasHeldPiece {
      game.heldTetromino = game.nextTetrominos[0]
    }
    TestStore.fill(rows: [0, 1], of: game)
    game.handleAction(.hold)
    #expect(game.state == .gameOver)
    #expect(felt.moments == [.gameOver])
  }

  @Test
  internal func nothingElseIsFelt() throws {
    let (game, felt): (GameManager, RumbleRecorder) = try Self.makeGame()
    let quiet: [PlayerAction] = [.moveLeft, .moveRight, .rotate, .hold, .pause, .resume]
    for action in quiet {
      game.handleAction(action)
    }
    game.softDrop()
    #expect(felt.moments.isEmpty)
  }

  // MARK: - Which pieces the controller feels

  @Test
  internal func onlyAPieceTheControllerPlayedRumbles() throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.atRest)
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
    controller.receiveControllerSnapshot(Self.hardDrop)
    #expect(rumble.moments == [.hardDrop])
    controller.receiveControllerSnapshot(Self.hardDrop)
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop])
  }

  @Test
  internal func aDropPressedWithAHoldRumbles() throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.holdAndDrop)
    #expect(rumble.moments == [.hardDrop])
  }

  @Test
  internal func aGameTheControllerLeftDoesNotRumble() throws {
    let (first, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let (second, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(first)
    controller.receiveControllerSnapshot(Self.rightHeld)
    controller.attach(second)
    first.hardDrop()
    #expect(rumble.moments.isEmpty)
    controller.detach(second)
    second.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test
  internal func pressesOutsidePlayDoNotCount() throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.menu)
    controller.receiveControllerSnapshot(.idle)
    controller.receiveControllerSnapshot(Self.rotate)
    controller.receiveControllerSnapshot(.idle)
    controller.receiveControllerSnapshot(Self.menu)
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test(arguments: [PlayerAction.pause, PlayerAction.hold, PlayerAction.newGame])
  internal func aPieceThatStartsOverDoesNotRumble(action: PlayerAction) throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rotate)
    controller.receiveControllerSnapshot(.idle)
    game.handleAction(action)
    if game.state == .paused {
      game.handleAction(.resume)
    }
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test
  internal func aPieceTheControllerRotatedRumbles() throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rotate)
    controller.receiveControllerSnapshot(.idle)
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop])
  }

  @Test
  internal func aDirectionReleasedWhilePausedDoesNotRumble() throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    controller.receiveControllerSnapshot(Self.menuWhileRightHeld)
    controller.receiveControllerSnapshot(.idle)
    game.handleAction(.resume)
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test
  internal func aRefusedHoldDoesNotCount() throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    game.handleAction(.hold)
    controller.receiveControllerSnapshot(Self.hold)
    controller.receiveControllerSnapshot(.idle)
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test
  internal func aControllerHoldThatEndsTheGameRumbles() throws {
    let (game, _): (GameManager, RumbleRecorder) = try Self.makeGame()
    let rumble: RumbleRecorder = RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    TestStore.fill(rows: [0, 1], of: game)
    controller.receiveControllerSnapshot(Self.hold)
    #expect(rumble.moments == [.gameOver])
  }
}
