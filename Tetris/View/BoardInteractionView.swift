//
//  BoardInteractionView.swift
//  Tetris
//
//  Created by David Solis on 12/24/26.
//

import SwiftUI

private let boardPadding: CGFloat = 8
private let boardCornerRadius: CGFloat = 20
private let tapWobblePoints: CGFloat = 10
private let longPressMilliseconds: Int = 500
private let halfCellFactor: CGFloat = 0.5
private let resetSpringDuration: Double = 0.08

internal struct BoardInteractionView: View {
  internal let gameManager: GameManager

  @Environment(\.scenePhase)
  private var scenePhase: ScenePhase
  @State private var dragCellOffset: Int = 0
  @State private var dragRowOffset: Int = 0
  @State private var cellWidth: CGFloat = 32
  @State private var horizontalDragOffset: CGFloat = 0
  @GestureState private var boardGestureActive: Bool = false
  @State private var primaryTouchID: SpatialEventCollection.Event.ID?
  @State private var secondaryTouchIDs: Set<SpatialEventCollection.Event.ID> = []
  @State private var touchOrigin: CGPoint = .zero
  @State private var touchTracker: BoardTouchTracker = BoardTouchTracker()
  @State private var longPressTask: Task<Void, Never>?

  internal var body: some View {
    let offset: CGFloat =
      touchTracker.controls(currentTurn: gameManager.fallingPieceTurn) ? horizontalDragOffset : 0
    GameBoardView(gameManager: gameManager, horizontalDragOffset: offset)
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
        SpatialEventGesture()
          .updating($boardGestureActive) { _, active, _ in active = true }
          .onChanged { events in handleBoardTouches(events) }
          .onEnded { events in
            handleBoardTouches(events, gestureEnded: true)
            resetBoardGesture()
          }
      )
      .onChange(of: boardGestureActive) { _, active in
        // The whole gesture can be canceled without calling onEnded.
        if !active { resetBoardGesture() }
      }
      .accessibilityAddTraits(.isButton)
      .accessibilityAction(.default) {
        gameManager.handleAction(.rotate)
      }
      .onDisappear { resetBoardGesture() }
      .onChange(of: scenePhase) { _, phase in
        if phase != .active { resetBoardGesture() }
      }
      .onChange(of: gameManager.state) { _, _ in
        spoilLongPress()
      }
      .onChange(of: gameManager.fallingPieceTurn) { _, turn in
        if !touchTracker.controls(currentTurn: turn) {
          spoilLongPress()
          handleDragEnd()
        }
      }
  }

  internal init(gameManager: GameManager) {
    self.gameManager = gameManager
  }

  private func handleBoardTouches(_ events: SpatialEventCollection, gestureEnded: Bool = false) {
    let activeEvents: [SpatialEventCollection.Event] = events.filter { $0.phase == .active }
    let activeIDs: [SpatialEventCollection.Event.ID] = activeEvents.map(\.id)
    secondaryTouchIDs.formIntersection(activeIDs)

    if let id = primaryTouchID {
      if let event = events.first(where: { $0.id == id }) {
        // A second finger cannot take over this gesture or turn a lift into a tap.
        let secondary: [SpatialEventCollection.Event.ID] = activeIDs.filter { $0 != id }
        if !secondary.isEmpty {
          secondaryTouchIDs.formUnion(secondary)
          spoilLongPress()
        }
        handleTrackedTouch(event, gestureEnded: gestureEnded)
        return
      }
      // A new event can arrive before the canceled gesture's state reset is observed.
      finishBoardTouch(phase: .cancelled)
    }
    guard !gestureEnded,
      let event = activeEvents.first(where: { !secondaryTouchIDs.contains($0.id) })
    else {
      return
    }
    primaryTouchID = event.id
    touchOrigin = event.location
    touchTracker.begin(turn: gameManager.fallingPieceTurn)
    if activeEvents.count == 1 {
      scheduleLongPress(for: event.id)
    } else {
      secondaryTouchIDs.formUnion(activeIDs.filter { $0 != event.id })
      spoilLongPress()
    }
  }

  private func handleTrackedTouch(
    _ event: SpatialEventCollection.Event, gestureEnded: Bool
  ) {
    let translation: CGSize = CGSize(
      width: event.location.x - touchOrigin.x, height: event.location.y - touchOrigin.y
    )
    let withinWobble: Bool = hypot(translation.width, translation.height) <= tapWobblePoints
    if event.phase == .active, !gestureEnded {
      if !withinWobble, touchTracker.controls(currentTurn: gameManager.fallingPieceTurn) {
        spoilLongPress()
        handleDragChange(translation)
      }
    } else {
      let phase: SpatialEventCollection.Event.Phase =
        gestureEnded && event.phase == .active ? .ended : event.phase
      finishBoardTouch(phase: phase, withinWobble: withinWobble)
    }
  }

  private func finishBoardTouch(
    phase: SpatialEventCollection.Event.Phase, withinWobble: Bool = false
  ) {
    let rotates: Bool = touchTracker.finish(
      phase: phase, currentTurn: gameManager.fallingPieceTurn, withinWobble: withinWobble
    )
    primaryTouchID = nil
    touchOrigin = .zero
    longPressTask?.cancel()
    longPressTask = nil
    handleDragEnd()
    if rotates { gameManager.handleAction(.rotate) }
  }

  private func resetBoardGesture() {
    finishBoardTouch(phase: .cancelled)
    secondaryTouchIDs.removeAll()
  }

  private func scheduleLongPress(for id: SpatialEventCollection.Event.ID) {
    longPressTask?.cancel()
    longPressTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(longPressMilliseconds))
      guard !Task.isCancelled, primaryTouchID == id else {
        return
      }
      if touchTracker.shouldDrop(currentTurn: gameManager.fallingPieceTurn) {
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

  private func handleDragChange(_ translation: CGSize) {
    let newColOffset: Int = Int(translation.width / cellWidth)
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
      translation.width - CGFloat(dragCellOffset) * cellWidth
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

    let newRowOffset: Int = max(0, Int(translation.height / cellWidth))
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
