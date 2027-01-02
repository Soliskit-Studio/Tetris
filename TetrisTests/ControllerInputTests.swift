//
//  ControllerInputTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/8/26.
//

import Foundation
import Testing

@testable import Tetris

@Suite("Controller Input")
internal struct ControllerInputTests {
  private static let allDown: ControllerInput = ControllerInput(
    menuPressed: true,
    bPressed: true,
    xPressed: true,
    aPressed: true,
    xAxis: 0.2,
    yAxis: -0.7
  )
  private static let rightHeld: ControllerInput = ControllerInput(
    menuPressed: false, bPressed: false, xPressed: false, aPressed: false, xAxis: 1, yAxis: 0
  )

  @Test
  internal func aFreshPressCounts() {
    let presses: ControllerInput = Self.allDown.newPresses(since: .idle)
    #expect(presses.menuPressed)
    #expect(presses.bPressed)
    #expect(presses.xPressed)
    #expect(presses.aPressed)
  }

  @Test
  internal func aHeldButtonDoesNotCountAgain() {
    let presses: ControllerInput = Self.allDown.newPresses(since: Self.allDown)
    #expect(!presses.menuPressed)
    #expect(!presses.bPressed)
    #expect(!presses.xPressed)
    #expect(!presses.aPressed)
  }

  @Test
  internal func onlyTheNewlyPressedButtonCounts() {
    let previous: ControllerInput = ControllerInput(
      menuPressed: false,
      bPressed: true,
      xPressed: false,
      aPressed: false,
      xAxis: 0,
      yAxis: 0
    )
    let presses: ControllerInput = Self.allDown.newPresses(since: previous)
    #expect(!presses.bPressed)
    #expect(presses.xPressed)
    #expect(presses.aPressed)
    #expect(presses.menuPressed)
  }

  @Test
  internal func releasingAndPressingAgainCountsAgain() {
    let released: ControllerInput = ControllerInput.idle.newPresses(since: Self.allDown)
    #expect(!released.bPressed)
    let again: ControllerInput = Self.allDown.newPresses(since: .idle)
    #expect(again.bPressed)
  }

  @Test
  internal func axesCarryOverUnchanged() {
    let presses: ControllerInput = Self.allDown.newPresses(since: Self.allDown)
    #expect(presses.xAxis == 0.2)
    #expect(presses.yAxis == -0.7)
  }

  @Test
  internal func theFartherPushedAxisWins() {
    #expect(ControllerInput.dominant(0.2, -1) == -1)
    #expect(ControllerInput.dominant(-0.8, 0.3) == -0.8)
  }

  @Test
  internal func theStickWinsATie() {
    #expect(ControllerInput.dominant(0.5, -0.5) == 0.5)
  }

  @Test
  internal func aCenteredStickLetsTheDPadSteer() {
    #expect(ControllerInput.dominant(0, 1) == 1)
    #expect(ControllerInput.dominant(0, 0) == 0)
  }

  @Test(.timeLimit(.minutes(1)))
  @MainActor
  internal func aStickHeldThroughAPauseNeedsAReleaseAfterResume() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let clock: ControllerDisconnectTests.ManualInputClock =
      ControllerDisconnectTests.ManualInputClock()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: NotificationCenter()
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    try await clock.settle { clock.pending == [.milliseconds(167)] }
    game.handleAction(.pause)
    try await clock.settle { clock.pending.isEmpty }
    game.handleAction(.resume)
    let column: Int = game.currentTetromino.position.column
    controller.receiveControllerSnapshot(Self.rightHeld)
    #expect(game.currentTetromino.position.column == column)
    controller.receiveControllerSnapshot(.idle)
    controller.receiveControllerSnapshot(Self.rightHeld)
    #expect(game.currentTetromino.position.column == column + 1)
    controller.receiveControllerSnapshot(.idle)
    try await clock.settle { clock.pending.isEmpty }
  }

  @Test
  @MainActor
  internal func aStickPushedDuringAPauseDoesNothingAfterResume() throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let controller: GameControllerManager = GameControllerManager(gameManager: game)
    game.handleAction(.pause)
    controller.receiveControllerSnapshot(Self.rightHeld)
    game.handleAction(.resume)
    let column: Int = game.currentTetromino.position.column
    controller.receiveControllerSnapshot(Self.rightHeld)
    #expect(game.currentTetromino.position.column == column)
    controller.receiveControllerSnapshot(.idle)
    controller.receiveControllerSnapshot(Self.rightHeld)
    #expect(game.currentTetromino.position.column == column + 1)
    controller.receiveControllerSnapshot(.idle)
  }
}
