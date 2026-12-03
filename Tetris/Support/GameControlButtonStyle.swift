//
//  GameControlButtonStyle.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

private let horizontalPadding: CGFloat = 20
private let verticalPadding: CGFloat = 12
private let pressedOpacity: Double = 0.7

internal struct GameControlButtonStyle: ButtonStyle {

  internal func makeBody(configuration: Self.Configuration) -> some View {
    configuration.label
      .padding(.horizontal, horizontalPadding)
      .padding(.vertical, verticalPadding)
      .foregroundColor(.white)
      .font(.headline)
      .opacity(configuration.isPressed ? pressedOpacity : 1.0)
      .glassEffect(.regular, in: .capsule)
  }
}
