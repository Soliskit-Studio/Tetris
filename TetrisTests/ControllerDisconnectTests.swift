//
//  ControllerDisconnectTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/17/26.
//

import Foundation
import GameController
import Testing

@testable import Tetris

@Suite("Controller Disconnect")
@MainActor
internal struct ControllerDisconnectTests {
  private static let rightHeld: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 1,
    yAxis: 0
  )
  private static let downHeld: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 0,
    yAxis: -1
  )

  @Test(.timeLimit(.minutes(1)))
  internal func aDisconnectStopsHeldMovement() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    let column: Int = game.currentTetromino.position.column
    try await clock.settle { clock.pending == [.milliseconds(167)] }
    try await clock.disconnect(through: center)
    #expect(game.currentTetromino.position.column == column)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aDisconnectStopsHeldSoftDrop() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.downHeld)
    try await clock.settle { clock.pending == [.milliseconds(50)] }
    // Sampled as the drop waits again, before gravity's own timer can run.
    var droppedFast: Bool = false
    clock.onWait = { droppedFast = game.hasFastGravityTick }
    try await clock.tick()
    #expect(droppedFast)
    game.softDrop()
    try await clock.disconnect(through: center)
    #expect(!game.hasFastGravityTick)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aDisconnectForgetsWhatTheControllerPlayed() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let rumble: ControllerRumbleTests.RumbleRecorder = ControllerRumbleTests.RumbleRecorder()
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: rumble, notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    controller.receiveControllerSnapshot(.idle)
    // A held drop that never ticks plays nothing, and its wait ending shows the disconnect landed.
    controller.receiveControllerSnapshot(Self.downHeld)
    try await clock.settle { clock.pending == [.milliseconds(50)] }
    try await clock.disconnect(through: center)
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aHeldDirectionPlaysTheNextPieceOnceItMovesIt() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let rumble: ControllerRumbleTests.RumbleRecorder = ControllerRumbleTests.RumbleRecorder()
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: rumble, notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    game.hardDrop()
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop])
    try await clock.settle { clock.pending == [.milliseconds(167)] }
    try await clock.tick()
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop, .hardDrop])
    controller.receiveControllerSnapshot(.idle)
  }
}
