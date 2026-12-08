//
//  ControllerInputTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/8/26.
//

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
}
