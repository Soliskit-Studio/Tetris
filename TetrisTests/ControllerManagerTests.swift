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
/// Long enough for auto-repeat to have moved a held piece several columns.
private let autoRepeatWaitMilliseconds: Int = 400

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

  @Test
  internal func attachingAnotherGameReleasesHeldInput() async throws {
    let first: GameManager = try TestStore.makeManager()
    let second: GameManager = try TestStore.makeManager()
    first.handleAction(.newGame)
    second.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: first)
    controller.receiveControllerSnapshot(Self.rightHeld)
    let firstColumn: Int = first.currentTetromino.position.column
    let secondColumn: Int = second.currentTetromino.position.column
    controller.attach(second)
    try await Task.sleep(for: .milliseconds(autoRepeatWaitMilliseconds))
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
  internal func detachingAnotherGameKeepsTheAttachedOne() throws {
    let game: GameManager = try TestStore.makeManager()
    let spare: GameManager = try TestStore.makeManager()
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    controller.detach(spare)
    #expect(controller.gameManager === game)
  }
}
