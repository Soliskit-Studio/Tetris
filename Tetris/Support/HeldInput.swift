//
//  HeldInput.swift
//  Tetris
//
//  Created by David Solis on 1/1/27.
//

import Foundation

private let dasDelayMilliseconds: Int = 167
private let arrIntervalMilliseconds: Int = 33
private let softDropIntervalMilliseconds: Int = 50

/// Repeats a held move or soft drop in one game, at the game's own pace.
@MainActor
internal class HeldInput {
  internal typealias Sleep = @MainActor @Sendable (Duration) async throws -> Void

  internal weak var game: GameManager?
  /// Called before the corresponding repeat, including the first sideways move.
  internal var onMove: ((GameManager) -> Void)?
  internal var onSoftDrop: ((GameManager) -> Void)?

  private var movementDirection: Direction?
  private var movementTask: Task<Void, Never>?
  private var softDropTask: Task<Void, Never>?
  private let sleep: Sleep

  /// DAS (Delayed Auto Shift) — initial delay before auto-repeat starts.
  private let dasDelay: Duration = .milliseconds(dasDelayMilliseconds)
  /// ARR (Auto Repeat Rate) — interval between repeated moves.
  private let arrInterval: Duration = .milliseconds(arrIntervalMilliseconds)

  internal convenience init() {
    self.init { duration in try await Task.sleep(for: duration) }
  }

  /// Tests pass their own sleep, so they don't wait.
  internal init(sleep: @escaping Sleep) {
    self.sleep = sleep
  }

  private func move(_ direction: Direction) {
    guard let game else {
      return
    }
    onMove?(game)
    game.handleAction(direction == .left ? .moveLeft : .moveRight)
  }

  private func drop() {
    guard let game else {
      return
    }
    onSoftDrop?(game)
    game.softDrop()
  }

  /// Moves at once, then keeps moving until it is stopped or changes direction.
  internal func startMoving(_ direction: Direction) {
    guard movementDirection != direction else {
      return
    }
    movementDirection = direction
    movementTask?.cancel()
    move(direction)
    movementTask = Task { [weak self, sleep, dasDelay, arrInterval] in
      var wait: Duration = dasDelay
      while !Task.isCancelled {
        try? await sleep(wait)
        guard !Task.isCancelled, let self else {
          return
        }
        move(direction)
        wait = arrInterval
      }
    }
  }

  internal func stopMoving() {
    movementTask?.cancel()
    movementTask = nil
    movementDirection = nil
  }

  internal func startSoftDrop() {
    guard softDropTask == nil else {
      return
    }
    softDropTask = Task { [weak self, sleep] in
      while !Task.isCancelled {
        try? await sleep(.milliseconds(softDropIntervalMilliseconds))
        guard !Task.isCancelled else {
          return
        }
        self?.drop()
      }
    }
  }

  internal func stopSoftDrop() {
    guard let softDropTask else {
      return
    }
    softDropTask.cancel()
    self.softDropTask = nil
    game?.endSoftDrop()
  }

  deinit {
    movementTask?.cancel()
    softDropTask?.cancel()
  }
}
