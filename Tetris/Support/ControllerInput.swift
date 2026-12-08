//
//  ControllerInput.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import Foundation

/// A snapshot of one game controller poll: button states and thumbstick axes.
internal struct ControllerInput: Sendable {
  /// A poll with every button up and both axes centered.
  internal static let idle: ControllerInput = Self(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 0,
    yAxis: 0
  )

  internal let menuPressed: Bool
  internal let bPressed: Bool
  internal let xPressed: Bool
  internal let aPressed: Bool
  internal let xAxis: Float
  internal let yAxis: Float

  /// Picks whichever of two axis readings is pushed further, so the stick and the D-pad
  /// can both steer.
  internal static func dominant(_ first: Float, _ second: Float) -> Float {
    abs(first) >= abs(second) ? first : second
  }

  /// Returns a poll whose buttons are down only if they were up in `previous`.
  ///
  /// Each button action should run once per press, so a button that is still held from the
  /// previous poll does not count. The axes carry over unchanged.
  internal func newPresses(since previous: Self) -> Self {
    Self(
      menuPressed: menuPressed && !previous.menuPressed,
      bPressed: bPressed && !previous.bPressed,
      xPressed: xPressed && !previous.xPressed,
      aPressed: aPressed && !previous.aPressed,
      xAxis: xAxis,
      yAxis: yAxis
    )
  }
}
