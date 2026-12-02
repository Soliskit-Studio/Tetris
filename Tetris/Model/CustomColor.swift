//
//  CustomColor.swift
//  Tetris
//
//  Created by David Solis on 3/24/24.
//

import SwiftUI

internal struct CustomColor: Codable, Equatable, Sendable {
  internal let red: Double
  internal let green: Double
  internal let blue: Double
  internal let opacity: Double

  internal var value: Color {
    Color(red: red, green: green, blue: blue, opacity: opacity)
  }

  internal init(from color: Color) {
    let resolved: Color.Resolved = color.resolve(in: EnvironmentValues())
    self.red = Double(resolved.red)
    self.green = Double(resolved.green)
    self.blue = Double(resolved.blue)
    self.opacity = Double(resolved.opacity)
  }
}
