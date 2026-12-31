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

  #if os(macOS)
    /// Returns the controls that have stayed down since this masked sample.
    internal func controlsStillHeld(in next: Self, threshold: Float) -> Self {
      Self(
        menuPressed: menuPressed && next.menuPressed,
        bPressed: bPressed && next.bPressed,
        xPressed: xPressed && next.xPressed,
        aPressed: aPressed && next.aPressed,
        xAxis: abs(xAxis) > threshold && abs(next.xAxis) > threshold ? next.xAxis : 0,
        yAxis: abs(yAxis) > threshold && abs(next.yAxis) > threshold ? next.yAxis : 0
      )
    }

    /// Ignores controls that were already held when another game lost focus.
    internal func removingHeld(_ held: Self, threshold: Float) -> Self {
      Self(
        menuPressed: menuPressed && !held.menuPressed,
        bPressed: bPressed && !held.bPressed,
        xPressed: xPressed && !held.xPressed,
        aPressed: aPressed && !held.aPressed,
        xAxis: abs(held.xAxis) > threshold ? 0 : xAxis,
        yAxis: abs(held.yAxis) > threshold ? 0 : yAxis
      )
    }
  #endif

  /// Whether this input moves, rotates, drops or holds a piece. Menu, up and a refused
  /// Hold do not.
  internal func playsPiece(threshold: Float, canHold: Bool) -> Bool {
    bPressed || aPressed || (xPressed && canHold) || steers(threshold: threshold)
  }

  /// Whether a held direction is moving or soft dropping pieces.
  internal func steers(threshold: Float) -> Bool {
    abs(xAxis) > threshold || yAxis < -threshold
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
