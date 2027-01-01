//
//  HeldInputTests.swift
//  TetrisTests
//
//  Created by David Solis on 1/1/27.
//

import Testing

@testable import Tetris

@Suite("Held Input")
@MainActor
internal struct HeldInputTests {
  /// Notes each wait and ends it at once, letting go after the last one.
  @MainActor
  internal final class WaitRecorder {
    internal private(set) var waits: [Duration] = []
    internal let limit: Int
    internal var letGo: (() -> Void)?

    internal init(limit: Int) {
      self.limit = limit
    }

    internal func sleep(for duration: Duration) async {
      waits.append(duration)
      if waits.count == limit {
        letGo?()
      }
      await Task.yield()
    }

    deinit {
      // Nothing to clean up.
    }
  }

  /// A new game and a held input that plays it without waiting.
  private static func makeGame(
    with recorder: WaitRecorder
  ) throws -> (game: GameManager, held: HeldInput) {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let held: HeldInput = HeldInput { duration in await recorder.sleep(for: duration) }
    held.game = game
    return (game, held)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aHeldMoveWaitsOnceThenRepeatsQuickly() async throws {
    let recorder: WaitRecorder = WaitRecorder(limit: 4)
    let (game, held): (GameManager, HeldInput) = try Self.makeGame(with: recorder)
    recorder.letGo = { [weak held] in held?.stopMoving() }
    let column: Int = game.currentTetromino.position.column
    held.startMoving(.left)
    #expect(game.currentTetromino.position.column == column - 1)
    while recorder.waits.count < recorder.limit {
      await Task.yield()
    }
    let (first, next): (Duration, Duration) = (.milliseconds(167), .milliseconds(33))
    #expect(recorder.waits == [first, next, next, next])
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aHeldSoftDropDropsARowAfterEachWait() async throws {
    let recorder: WaitRecorder = WaitRecorder(limit: 4)
    let (game, held): (GameManager, HeldInput) = try Self.makeGame(with: recorder)
    recorder.letGo = { [weak held] in held?.stopSoftDrop() }
    held.startSoftDrop()
    while recorder.waits.count < recorder.limit {
      await Task.yield()
    }
    #expect(recorder.waits == Array(repeating: .milliseconds(50), count: 4))
    #expect(game.currentTetromino.position.row == 3)
    #expect(!game.hasFastGravityTick)
  }
}
