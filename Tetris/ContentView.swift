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
private let boardPadding: CGFloat = 8
private let boardCornerRadius: CGFloat = 20
private let tapWobblePoints: CGFloat = 10
private let longPressMilliseconds: Int = 500
private let halfCellFactor: CGFloat = 0.5
private let resetSpringDuration: Double = 0.08

internal struct ContentView: View {
  @Environment(\.scenePhase)
  private var scenePhase: ScenePhase

  #if os(macOS)
    @State private var gameManager: GameManager
  #else
    @State private var gameManager: GameManager = GameManager()
  #endif

  @AppStorage("highScore")
  private var highScore: Int = 0
  @State private var dragCellOffset: Int = 0
  @State private var dragRowOffset: Int = 0
  @State private var cellWidth: CGFloat = 32
  @State private var horizontalDragOffset: CGFloat = 0
  @State private var touchTracker: BoardTouchTracker = BoardTouchTracker()
  @State private var longPressTask: Task<Void, Never>?

  internal var body: some View {
    ZStack {
      backgroundGradient

      GlassEffectContainer {
        VStack(spacing: mainStackSpacing) {
          scoreHeader
          previewRow
          boardView
          ButtonView(gameManager: gameManager)
        }
        .padding()
      }
    }
    .background {
      #if canImport(UIKit)
        KeyboardInputView(
          moveLeft: { gameManager.handleAction(.moveLeft) },
          moveRight: { gameManager.handleAction(.moveRight) },
          rotate: { gameManager.handleAction(.rotate) },
          drop: { gameManager.handleAction(.drop) },
          hold: { gameManager.handleAction(.hold) }
        )
      #elseif os(macOS)
        ControllerWindowFocus(game: gameManager)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      #endif
    }
    .onAppear {
      #if !os(macOS)
        GameControllerManager.shared.attach(gameManager)
      #endif
    }
    .onDisappear {
      GameControllerManager.shared.detach(gameManager)
    }
    .onChange(of: scenePhase) { _, newPhase in
      #if !os(macOS)
        if newPhase == .active {
          GameControllerManager.shared.attach(gameManager)
        }
      #endif
      if newPhase != .active {
        gameManager.pauseForBackground()
      }
    }
    .onChange(of: gameManager.state) { _, _ in
      spoilLongPress()
    }
    // The next piece starts on its own column, even under a resting finger.
    .onChange(of: gameManager.currentTetromino.id) { horizontalDragOffset = 0 }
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

  private var boardView: some View {
    GameBoardView(gameManager: gameManager, horizontalDragOffset: horizontalDragOffset)
      .aspectRatio(CGFloat(gameManager.columns) / CGFloat(gameManager.rows), contentMode: .fit)
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.width / CGFloat(gameManager.columns)
      } action: { newValue in
        cellWidth = newValue
        // A resize moves the board under the finger, so a held press is canceled.
        spoilLongPress()
      }
      .padding(boardPadding)
      .glassEffect(.regular, in: .rect(cornerRadius: boardCornerRadius))
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { gesture in
            handleTouchChange(gesture)
          }
          .onEnded { gesture in
            handleTouchEnd(gesture)
          }
      )
      .simultaneousGesture(
        SpatialEventGesture()
          .onChanged { events in
            // A second finger spoils the press: no drop and no rotate.
            let activeTouches: Int = events.count { $0.phase == .active }
            if activeTouches > 1 {
              spoilLongPress()
            }
          }
      )
      .accessibilityAddTraits(.isButton)
      .accessibilityAction(.default) {
        gameManager.handleAction(.rotate)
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

  private func handleTouchChange(_ gesture: DragGesture.Value) {
    let currentPieceID: UUID = gameManager.currentTetromino.id
    if touchTracker.isNewTouch(from: gesture.startLocation) {
      // A canceled touch never reaches its end, so clear what it left behind.
      handleDragEnd()
      touchTracker.begin(pieceID: currentPieceID, from: gesture.startLocation)
      scheduleLongPress()
    }
    let distance: CGFloat = hypot(gesture.translation.width, gesture.translation.height)
    if distance > tapWobblePoints, touchTracker.controls(currentPieceID: currentPieceID) {
      // Past the tap wobble this is a drag: it can no longer drop or rotate.
      spoilLongPress()
      handleDragChange(gesture)
    }
  }

  private func handleTouchEnd(_ gesture: DragGesture.Value) {
    let distance: CGFloat = hypot(gesture.translation.width, gesture.translation.height)
    let liftIsTap: Bool = touchTracker.liftIsTap(currentPieceID: gameManager.currentTetromino.id)
    if distance <= tapWobblePoints, liftIsTap {
      gameManager.handleAction(.rotate)
    }
    longPressTask?.cancel()
    longPressTask = nil
    touchTracker.end()
    handleDragEnd()
  }

  private func scheduleLongPress() {
    longPressTask?.cancel()
    longPressTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(longPressMilliseconds))
      guard !Task.isCancelled else {
        return
      }
      if touchTracker.shouldDrop(currentPieceID: gameManager.currentTetromino.id) {
        // The drop ends the press's control, so the lift is not a tap.
        touchTracker.noteDrop()
        gameManager.handleAction(.drop)
      }
    }
  }

  private func spoilLongPress() {
    touchTracker.spoil()
    longPressTask?.cancel()
    longPressTask = nil
  }

  private func handleDragChange(_ gesture: DragGesture.Value) {
    let newColOffset: Int = Int(gesture.translation.width / cellWidth)
    let colDelta: Int = newColOffset - dragCellOffset
    if colDelta != 0 {
      let action: PlayerAction = colDelta > 0 ? .moveRight : .moveLeft
      for _ in 0..<abs(colDelta) {
        gameManager.handleAction(action)
      }
      dragCellOffset = newColOffset
    }

    // Fractional offset within the current cell for smooth visual tracking
    let fractional: CGFloat =
      gesture.translation.width - CGFloat(dragCellOffset) * cellWidth
    let clamped: CGFloat = max(
      -cellWidth * halfCellFactor, min(cellWidth * halfCellFactor, fractional)
    )

    // Clamp further so the piece doesn't visually leave the board
    let tetromino: Tetromino = gameManager.currentTetromino
    let leftmostCol: Int = tetromino.shape.reduce(Int.max) { result, row in
      let minInRow: Int =
        row.enumerated().filter(\.element).map(\.offset).min() ?? Int.max
      return min(result, minInRow)
    }
    let rightmostCol: Int = tetromino.shape.reduce(Int.min) { result, row in
      let maxInRow: Int =
        row.enumerated().filter(\.element).map(\.offset).max() ?? Int.min
      return max(result, maxInRow)
    }
    let leftPixelMargin: CGFloat =
      CGFloat(tetromino.position.column + leftmostCol) * cellWidth
    let rightPixelMargin: CGFloat =
      (CGFloat(gameManager.columns - 1 - (tetromino.position.column + rightmostCol))) * cellWidth
    horizontalDragOffset = max(-leftPixelMargin, min(rightPixelMargin, clamped))

    let newRowOffset: Int = max(0, Int(gesture.translation.height / cellWidth))
    let rowDelta: Int = newRowOffset - dragRowOffset
    if rowDelta > 0 {
      for _ in 0..<rowDelta {
        gameManager.softDrop()
      }
      dragRowOffset = newRowOffset
    }
  }

  private func handleDragEnd() {
    if dragRowOffset > 0 {
      gameManager.endSoftDrop()
    }
    dragCellOffset = 0
    dragRowOffset = 0
    withAnimation(.interpolatingSpring(duration: resetSpringDuration, bounce: 0)) {
      horizontalDragOffset = 0
    }
  }
}

#Preview("Content View") {
  ContentView()
}
