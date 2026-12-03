//
//  ControllerInput.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import Foundation

/// A snapshot of one game controller poll: button states and thumbstick axes.
internal struct ControllerInput: Sendable {
  internal let menuPressed: Bool
  internal let bPressed: Bool
  internal let xPressed: Bool
  internal let aPressed: Bool
  internal let xAxis: Float
  internal let yAxis: Float
}
