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

/// Time for a new controller manager to start listening for disconnects.
private let listenerStartMilliseconds: Int = 50
/// Long enough for auto-repeat to have moved a held piece several columns.
private let autoRepeatWaitMilliseconds: Int = 400
/// Long enough for a held soft drop to have ticked at least once.
private let softDropWaitMilliseconds: Int = 120
/// Long enough for a released soft drop to have handed back to normal gravity.
private let releaseWaitMilliseconds: Int = 150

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

  @Test
  internal func aDisconnectStopsHeldMovement() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = GameControllerManager(
      rumble: ControllerRumble(), notificationCenter: center
    )
    controller.attach(game)
    try await Task.sleep(for: .milliseconds(listenerStartMilliseconds))
    controller.receiveControllerSnapshot(Self.rightHeld)
    let column: Int = game.currentTetromino.position.column
    center.post(name: .GCControllerDidDisconnect, object: nil)
    try await Task.sleep(for: .milliseconds(autoRepeatWaitMilliseconds))
    #expect(game.currentTetromino.position.column == column)
  }

  @Test
  internal func aDisconnectStopsHeldSoftDrop() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = GameControllerManager(
      rumble: ControllerRumble(), notificationCenter: center
    )
    controller.attach(game)
    try await Task.sleep(for: .milliseconds(listenerStartMilliseconds))
    controller.receiveControllerSnapshot(Self.downHeld)
    try await Task.sleep(for: .milliseconds(softDropWaitMilliseconds))
    #expect(game.hasFastGravityTick)
    center.post(name: .GCControllerDidDisconnect, object: nil)
    try await Task.sleep(for: .milliseconds(releaseWaitMilliseconds))
    #expect(!game.hasFastGravityTick)
  }

  @Test
  internal func aDisconnectForgetsWhatTheControllerPlayed() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let rumble: ControllerRumbleTests.RumbleRecorder = ControllerRumbleTests.RumbleRecorder()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = GameControllerManager(
      rumble: rumble, notificationCenter: center
    )
    controller.attach(game)
    try await Task.sleep(for: .milliseconds(listenerStartMilliseconds))
    controller.receiveControllerSnapshot(Self.rightHeld)
    controller.receiveControllerSnapshot(.idle)
    center.post(name: .GCControllerDidDisconnect, object: nil)
    try await Task.sleep(for: .milliseconds(releaseWaitMilliseconds))
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test
  internal func aHeldDirectionPlaysTheNextPieceOnceItMovesIt() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let rumble: ControllerRumbleTests.RumbleRecorder = ControllerRumbleTests.RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    game.hardDrop()
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop])
    try await Task.sleep(for: .milliseconds(autoRepeatWaitMilliseconds))
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop, .hardDrop])
    controller.receiveControllerSnapshot(.idle)
  }
}
