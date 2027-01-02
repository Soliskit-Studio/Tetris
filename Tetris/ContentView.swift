//
//  ContentView.swift
//  Tetris
//
//  Created by David Solis on 6/15/24.
//

import SwiftUI

private let mainStackSpacing: CGFloat = 16
private let meshGridSize: Int = 3
private let meshMidpoint: Float = 0.5
private let headerSpacing: CGFloat = 4
private let previewSpacing: CGFloat = 4
private let headerHorizontalPadding: CGFloat = 24
private let headerVerticalPadding: CGFloat = 12
private let largePreviewSize: CGFloat = 60
private let smallPreviewSize: CGFloat = 44
private let upcomingTetrominoCount: Int = 3
private let dimmedPreviewOpacity: Double = 0.6

internal struct ContentView: View {
  @Environment(\.scenePhase)
  private var scenePhase: ScenePhase

  #if os(macOS)
    @FocusState private var focusedButton: ButtonView.Control?
    @State private var gameManager: GameManager
  #else
    @State private var gameManager: GameManager = GameManager()
  #endif

  @AppStorage("highScore")
  private var highScore: Int = 0

  internal var body: some View {
    ZStack {
      backgroundGradient

      GlassEffectContainer {
        VStack(spacing: mainStackSpacing) {
          scoreHeader
          previewRow
          BoardInteractionView(gameManager: gameManager)
          #if os(macOS)
            ButtonView(gameManager: gameManager, focus: $focusedButton)
          #else
            ButtonView(gameManager: gameManager)
          #endif
        }
        .padding()
      }
    }
    .background {
      #if os(macOS)
        ControllerWindowFocus(game: gameManager, controlHasFocus: focusedButton != nil)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      #endif
    }
    .onAppear {
      #if !os(macOS)
        if scenePhase == .active {
          GameControllerManager.shared.attach(gameManager)
        }
      #endif
    }
    .onDisappear {
      // Closing the Mac window quits the app, so pause, which saves the game.
      gameManager.pauseForBackground()
      GameControllerManager.shared.detach(gameManager)
    }
    .onChange(of: scenePhase) { _, newPhase in
      #if !os(macOS)
        if newPhase == .active {
          GameControllerManager.shared.attach(gameManager)
        } else {
          GameControllerManager.shared.detach(gameManager)
        }
      #endif
      if newPhase != .active {
        gameManager.pauseForBackground()
      }
    }
  }

  private var backgroundGradient: some View {
    MeshGradient(
      width: meshGridSize,
      height: meshGridSize,
      points: [
        SIMD2(0.0, 0.0), SIMD2(meshMidpoint, 0.0), SIMD2(1.0, 0.0),
        SIMD2(0.0, meshMidpoint), SIMD2(meshMidpoint, meshMidpoint), SIMD2(1.0, meshMidpoint),
        SIMD2(0.0, 1.0), SIMD2(meshMidpoint, 1.0), SIMD2(1.0, 1.0),
      ],
      colors: [
        .indigo, .purple, .blue,
        .blue, .cyan, .indigo,
        .purple, .blue, .teal,
      ]
    )
    .ignoresSafeArea()
  }

  private var scoreHeader: some View {
    VStack(spacing: headerSpacing) {
      Text("Score: \(gameManager.score)")
        .font(.title2.bold().monospacedDigit())
      Text("High Score: \(highScore)")
        .font(.caption.monospacedDigit())
    }
    .foregroundStyle(.white)
    .padding(.horizontal, headerHorizontalPadding)
    .padding(.vertical, headerVerticalPadding)
    .glassEffect(.regular, in: .capsule)
  }

  private var previewRow: some View {
    HStack(alignment: .top) {
      TetrominoPreview(tetromino: gameManager.heldTetromino, size: largePreviewSize)
        .onTapGesture {
          gameManager.handleAction(.hold)
        }
        .accessibilityAddTraits(.isButton)
      Spacer()
      HStack(spacing: previewSpacing) {
        ForEach(
          Array(gameManager.nextTetrominos.prefix(upcomingTetrominoCount).enumerated()),
          id: \.element.id
        ) { index, tetromino in
          TetrominoPreview(
            tetromino: tetromino, size: index == 0 ? largePreviewSize : smallPreviewSize
          )
          .opacity(index == 0 ? 1.0 : dimmedPreviewOpacity)
        }
      }
    }
  }

  #if os(macOS)
    internal init() {
      self.init(gameManager: GameManager())
    }

    internal init(gameManager: GameManager) {
      _gameManager = State(initialValue: gameManager)
    }
  #endif
}

#Preview("Content View") {
  ContentView()
}
