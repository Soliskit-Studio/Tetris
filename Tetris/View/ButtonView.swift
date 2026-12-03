//
//  ButtonView.swift
//  Tetris
//
//  Created by David Solis on 3/21/24.
//

import SwiftUI

private let controlButtonIconSize: CGFloat = 50

internal struct ButtonView: View {
  @AppStorage("isSessionSaved")
  private var isSessionSaved: Bool = false
  internal var gameManager: GameManager

  internal var body: some View {
    HStack {
      if gameManager.state == .gameOver {
        Button("New Game") {
          gameManager.handleAction(.newGame)
        }
        .buttonStyle(GameControlButtonStyle())
        if isSessionSaved {
          Button("Continue") {
            gameManager.handleAction(.continueGame)
          }
          .buttonStyle(GameControlButtonStyle())
        }
      } else {
        Spacer()
        if gameManager.state == .paused {
          resumeButton
        } else if gameManager.state == .playing {
          pauseButton
        }
      }
    }
  }

  private var resumeButton: some View {
    Button(
      action: {
        gameManager.handleAction(.resume)
      },
      label: {
        Image(systemName: "play.circle.fill")
          .resizable()
          .scaledToFit()
          .frame(width: controlButtonIconSize, height: controlButtonIconSize)
          .foregroundStyle(.white)
      }
    )
    .glassEffect(.regular, in: .circle)
  }

  private var pauseButton: some View {
    Button(
      action: {
        gameManager.handleAction(.pause)
      },
      label: {
        Image(systemName: "pause.circle.fill")
          .resizable()
          .scaledToFit()
          .frame(width: controlButtonIconSize, height: controlButtonIconSize)
          .foregroundStyle(.white)
      }
    )
    .glassEffect(.regular, in: .circle)
  }
}

#Preview("Button View") {
  ButtonView(gameManager: GameManager())
}
