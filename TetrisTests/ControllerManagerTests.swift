//
//  ControllerManagerTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/19/26.
//

import Foundation
import Testing

@testable import Tetris

/// Time for a new controller manager to start listening for controllers.
private let listenerStartMilliseconds: Int = 50

@Suite("Controller Manager")
@MainActor
internal struct ControllerManagerTests {
  private static let rightHeld: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 1,
    yAxis: 0
  )

  private static let leftHeld: ControllerInput = ControllerInput(
    menuPressed: false, bPressed: false, xPressed: false, aPressed: false, xAxis: -1, yAxis: 0
  )
  private static let rotatePressed: ControllerInput = ControllerInput(
    menuPressed: false, bPressed: true, xPressed: false, aPressed: false, xAxis: 0, yAxis: 0
  )
  private static let downHeld: ControllerInput = ControllerInput(
    menuPressed: false, bPressed: false, xPressed: false, aPressed: false, xAxis: 0, yAxis: -1
  )

  @Test
  internal func anUnusedManagerIsFreed() async throws {
    weak var released: GameControllerManager?
    do {
      let controller: GameControllerManager = GameControllerManager()
      released = controller
      try await Task.sleep(for: .milliseconds(listenerStartMilliseconds))
    }
    #expect(released == nil)
  }

  @Test
  internal func inputGoesToTheLastAttachedGame() throws {
    let first: GameManager = try TestStore.makeManager()
    let second: GameManager = try TestStore.makeManager()
    first.handleAction(.newGame)
    second.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: first)
    controller.attach(second)
    let firstColumn: Int = first.currentTetromino.position.column
    let secondColumn: Int = second.currentTetromino.position.column
    controller.receiveControllerSnapshot(Self.rightHeld)
    #expect(controller.gameManager === second)
    #expect(first.currentTetromino.position.column == firstColumn)
    #expect(second.currentTetromino.position.column == secondColumn + 1)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func attachingAnotherGameReleasesHeldInput() async throws {
    let first: GameManager = try TestStore.makeManager()
    let second: GameManager = try TestStore.makeManager()
    first.handleAction(.newGame)
    second.handleAction(.newGame)
    let clock: ControllerDisconnectTests.ManualInputClock =
      ControllerDisconnectTests.ManualInputClock()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: NotificationCenter()
    )
    controller.attach(first)
    controller.receiveControllerSnapshot(Self.rightHeld)
    try await clock.settle { clock.pending == [.milliseconds(167)] }
    let firstColumn: Int = first.currentTetromino.position.column
    let secondColumn: Int = second.currentTetromino.position.column
    controller.attach(second)
    try await clock.settle { clock.pending.isEmpty }
    #expect(first.currentTetromino.position.column == firstColumn)
    #expect(second.currentTetromino.position.column == secondColumn)
  }

  @Test
  internal func aDetachedGameGetsNoInput() throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    controller.detach(game)
    let column: Int = game.currentTetromino.position.column
    controller.receiveControllerSnapshot(Self.rightHeld)
    #expect(controller.gameManager == nil)
    #expect(game.currentTetromino.position.column == column)
  }

  @Test
  internal func inputHeldWhileDetachedNeedsAReleaseAfterAttaching() throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    let held: ControllerInput = ControllerInput(
      menuPressed: false, bPressed: false, xPressed: false, aPressed: true, xAxis: 1, yAxis: 0
    )
    controller.detach(game)
    controller.receiveControllerSnapshot(held)
    controller.attach(game)
    let position: Position = game.currentTetromino.position
    controller.receiveControllerSnapshot(held)
    #expect(game.currentTetromino.position == position)
    #expect(TestStore.filledCount(of: game) == 0)
    controller.receiveControllerSnapshot(.idle)
    controller.receiveControllerSnapshot(Self.rightHeld)
    #expect(game.currentTetromino.position.column == position.column + 1)
    controller.receiveControllerSnapshot(held)
    #expect(TestStore.filledCount(of: game) == 4)
  }

  @Test
  internal func anotherControllersSampleCannotReleaseAHeldButtonOrStick() throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    let first: ObjectIdentifier = ObjectIdentifier(game)
    let second: ObjectIdentifier = ObjectIdentifier(controller)
    let held: ControllerInput = ControllerInput(
      menuPressed: false, bPressed: false, xPressed: false, aPressed: true, xAxis: 1, yAxis: 0
    )
    controller.detach(game)
    controller.receiveControllerSnapshot(held, from: first)
    controller.receiveControllerSnapshot(.idle, from: second)
    controller.attach(game)
    controller.receiveControllerSnapshot(held, from: first)
    #expect(TestStore.filledCount(of: game) == 0)
    let column: Int = game.currentTetromino.position.column
    controller.receiveControllerSnapshot(.idle, from: second)
    controller.receiveControllerSnapshot(Self.rightHeld, from: first)
    #expect(game.currentTetromino.position.column == column)
    // The second controller can play, even while the first still has a control blocked.
    controller.receiveControllerSnapshot(held, from: second)
    #expect(TestStore.filledCount(of: game) == 4)
    controller.receiveControllerSnapshot(.idle, from: first)
    controller.receiveControllerSnapshot(held, from: first)
    #expect(TestStore.filledCount(of: game) == 8)
  }

  @Test
  internal func disconnectOnlyForgetsTheDepartingControllersRumble() throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let rumble: ControllerRumbleTests.RumbleRecorder = ControllerRumbleTests.RumbleRecorder()
    let controller: GameControllerManager = GameControllerManager(rumble: rumble)
    let first: ObjectIdentifier = ObjectIdentifier(game)
    let second: ObjectIdentifier = ObjectIdentifier(controller)
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rotatePressed, from: first)
    controller.receiveControllerSnapshot(.idle, from: second)
    controller.controllerDisconnected(second)
    game.hardDrop()
    #expect(rumble.sources == [first])
    controller.receiveControllerSnapshot(Self.rotatePressed, from: second)
    controller.receiveControllerSnapshot(.idle, from: first)
    controller.receiveControllerSnapshot(Self.rotatePressed, from: first)
    controller.controllerDisconnected(first)
    game.hardDrop()
    #expect(rumble.sources == [first, second])
    game.hardDrop()
    #expect(rumble.sources == [first, second])
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aHeldAxisSurvivesAnotherControllersIdlePressAndDisconnect() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let clock: ControllerDisconnectTests.ManualInputClock =
      ControllerDisconnectTests.ManualInputClock()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: NotificationCenter()
    )
    controller.attach(game)
    let first: ObjectIdentifier = ObjectIdentifier(game)
    let second: ObjectIdentifier = ObjectIdentifier(controller)
    controller.receiveControllerSnapshot(Self.rightHeld, from: first)
    controller.receiveControllerSnapshot(.idle, from: second)
    controller.receiveControllerSnapshot(Self.rotatePressed, from: second)
    controller.controllerDisconnected(second)
    let column: Int = game.currentTetromino.position.column
    try await clock.settle { clock.pending == [.milliseconds(167)] }
    try await clock.tick()
    #expect(game.currentTetromino.position.column == column + 1)
    #expect(clock.pending == [.milliseconds(33)])
  }

  @Test(.timeLimit(.minutes(1)))
  internal func twoControllersCanHoldDifferentAxesWithoutStoppingEachOther() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let clock: ControllerDisconnectTests.ManualInputClock =
      ControllerDisconnectTests.ManualInputClock()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: NotificationCenter()
    )
    controller.attach(game)
    let first: ObjectIdentifier = ObjectIdentifier(game)
    let second: ObjectIdentifier = ObjectIdentifier(controller)
    controller.receiveControllerSnapshot(Self.rightHeld, from: first)
    controller.receiveControllerSnapshot(Self.downHeld, from: second)
    let position: Position = game.currentTetromino.position
    try await clock.settle { clock.pending == [.milliseconds(50), .milliseconds(167)] }
    // Sampled as the drop waits again, before gravity's own timer can run.
    var droppedFast: Bool = false
    clock.onWait = { droppedFast = droppedFast || game.hasFastGravityTick }
    try await clock.tick()
    #expect(game.currentTetromino.position.column > position.column)
    #expect(droppedFast)
    game.softDrop()
    controller.receiveControllerSnapshot(.idle, from: first)
    #expect(game.hasFastGravityTick)
    controller.controllerDisconnected(second)
    #expect(!game.hasFastGravityTick)
    try await clock.settle { clock.pending.isEmpty }
  }

  @Test(arguments: [true, false])
  internal func theMoveAxisFallsBackToItsPreviousOwner(disconnect: Bool) throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    let first: ObjectIdentifier = ObjectIdentifier(game)
    let second: ObjectIdentifier = ObjectIdentifier(controller)
    controller.receiveControllerSnapshot(Self.rightHeld, from: first)
    controller.receiveControllerSnapshot(Self.leftHeld, from: second)
    let column: Int = game.currentTetromino.position.column
    // A new packet with the same stick held is not a new claim to the axis.
    controller.receiveControllerSnapshot(Self.rightHeld, from: first)
    #expect(game.currentTetromino.position.column == column)
    if disconnect {
      controller.controllerDisconnected(second)
    } else {
      controller.receiveControllerSnapshot(.idle, from: second)
    }
    #expect(game.currentTetromino.position.column == column + 1)
  }

  @Test
  internal func registeringAHeldControllerDoesNotPlayOrOverwriteLiveInput() throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    let source: ObjectIdentifier = ObjectIdentifier(game)
    let column: Int = game.currentTetromino.position.column
    controller.registerController(Self.rightHeld, from: source)
    controller.registerController(.idle, from: source)
    controller.receiveControllerSnapshot(Self.rightHeld, from: source)
    #expect(game.currentTetromino.position.column == column)
    controller.receiveControllerSnapshot(.idle, from: source)
    controller.receiveControllerSnapshot(Self.rightHeld, from: source)
    #expect(game.currentTetromino.position.column == column + 1)
    controller.registerController(Self.leftHeld, from: source)
    controller.receiveControllerSnapshot(Self.leftHeld, from: source)
    #expect(game.currentTetromino.position.column == column)
  }

  @Test
  internal func detachingAnotherGameKeepsTheAttachedOne() throws {
    let game: GameManager = try TestStore.makeManager()
    let spare: GameManager = try TestStore.makeManager()
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    controller.detach(spare)
    #expect(controller.gameManager === game)
  }
}
