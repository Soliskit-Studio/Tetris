//
//  ButtonView.swift
//  Tetris
//
//  Created by David Solis on 3/21/24.
//

import SwiftUI

private let controlButtonIconSize: CGFloat = 50

internal struct ButtonView: View {
  internal enum Control: Hashable {
    case continueGame
    case newGame
    case pause
    case resume
  }

  @AppStorage("isSessionSaved")
  private var isSessionSaved: Bool = false
  internal var gameManager: GameManager
  internal var focus: FocusState<Control?>.Binding?

  internal var body: some View {
    HStack {
      if gameManager.state == .gameOver {
        trackFocus(.newGame) {
          Button("New Game") {
            gameManager.handleAction(.newGame)
          }
          .buttonStyle(GameControlButtonStyle())
        }
        if isSessionSaved {
          trackFocus(.continueGame) {
            Button("Continue") {
              gameManager.handleAction(.continueGame)
            }
            .buttonStyle(GameControlButtonStyle())
          }
        }
      } else {
        Spacer()
        if gameManager.state == .paused {
          trackFocus(.resume) { resumeButton }
        } else if gameManager.state == .playing {
          trackFocus(.pause) { pauseButton }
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

  @ViewBuilder
  private func trackFocus<Content: View>(
    _ control: Control, @ViewBuilder content: () -> Content
  ) -> some View {
    if let focus {
      content().focused(focus, equals: control)
    } else {
      content()
    }
  }
}

#Preview("Button View") {
  ButtonView(gameManager: GameManager())
}
