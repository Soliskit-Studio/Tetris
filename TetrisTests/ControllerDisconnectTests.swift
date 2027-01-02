//
//  ControllerDisconnectTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/17/26.
//

import Foundation
import GameController
import Testing

@testable import Tetris

@Suite("Controller Disconnect")
@MainActor
internal struct ControllerDisconnectTests {
  /// Holds each of a held input's waits until the test ends it.
  @MainActor
  internal final class ManualInputClock {
    private var waits: [UUID: (Duration, AsyncStream<Void>.Continuation)] = [:]
    /// Runs as each wait begins, right after any repeat before it.
    internal var onWait: (() -> Void)?
    internal var pending: [Duration] { waits.values.map(\.0).sorted() }

    internal func controller(
      rumble: ControllerRumble, notificationCenter: NotificationCenter
    ) -> GameControllerManager {
      let held: HeldInput = HeldInput { duration in try await self.sleep(for: duration) }
      return GameControllerManager(
        rumble: rumble, notificationCenter: notificationCenter, held: held
      )
    }

    private func sleep(for duration: Duration) async throws {
      let (wake, signal): (AsyncStream<Void>, AsyncStream<Void>.Continuation) =
        AsyncStream<Void>.makeStream()
      let wait: UUID = UUID()
      waits[wait] = (duration, signal)
      defer { waits[wait] = nil }
      onWait?()
      var result: AsyncStream<Void>.Iterator = wake.makeAsyncIterator()
      _ = await result.next(isolation: #isolation)
      try Task.checkCancellation()
    }

    /// Lets other work run until `isSettled`, however long the machine takes.
    internal func settle(until isSettled: () -> Bool) async throws {
      while !isSettled() {
        try Task.checkCancellation()
        await Task.yield()
      }
    }

    /// Ends every pending wait and returns once each repeat is waiting again.
    internal func tick() async throws {
      let ended: [UUID: (Duration, AsyncStream<Void>.Continuation)] = waits
      waits.removeAll()
      for (_, signal) in ended.values {
        signal.yield(())
        signal.finish()
      }
      try await settle { waits.count == ended.count }
    }

    /// Posts until the manager has let go, since it may not be listening yet.
    internal func disconnect(through center: NotificationCenter) async throws {
      repeat {
        center.post(name: .GCControllerDidDisconnect, object: nil)
        try Task.checkCancellation()
        await Task.yield()
      } while !waits.isEmpty
    }

    deinit {
      // Nothing to clean up.
    }
  }

  private static let rightHeld: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 1,
    yAxis: 0
  )
  private static let downHeld: ControllerInput = ControllerInput(
    menuPressed: false,
    bPressed: false,
    xPressed: false,
    aPressed: false,
    xAxis: 0,
    yAxis: -1
  )

  @Test(.timeLimit(.minutes(1)))
  internal func aDisconnectStopsHeldMovement() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    let column: Int = game.currentTetromino.position.column
    try await clock.settle { clock.pending == [.milliseconds(167)] }
    try await clock.disconnect(through: center)
    #expect(game.currentTetromino.position.column == column)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aDisconnectStopsHeldSoftDrop() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: ControllerRumble(), notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.downHeld)
    try await clock.settle { clock.pending == [.milliseconds(50)] }
    // Sampled as the drop waits again, before gravity's own timer can run.
    var droppedFast: Bool = false
    clock.onWait = { droppedFast = game.hasFastGravityTick }
    try await clock.tick()
    #expect(droppedFast)
    // Disconnect with no suspension, so gravity's timer cannot clear the fast tick first.
    game.softDrop()
    #expect(game.hasFastGravityTick)
    controller.controllerDisconnected(nil)
    #expect(!game.hasFastGravityTick)
    try await clock.settle { clock.pending.isEmpty }
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aDisconnectForgetsWhatTheControllerPlayed() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let rumble: ControllerRumbleTests.RumbleRecorder = ControllerRumbleTests.RumbleRecorder()
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: rumble, notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    controller.receiveControllerSnapshot(.idle)
    // A held drop that never ticks plays nothing, and its wait ending shows the disconnect landed.
    controller.receiveControllerSnapshot(Self.downHeld)
    try await clock.settle { clock.pending == [.milliseconds(50)] }
    try await clock.disconnect(through: center)
    game.hardDrop()
    #expect(rumble.moments.isEmpty)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func aHeldDirectionPlaysTheNextPieceOnceItMovesIt() async throws {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let rumble: ControllerRumbleTests.RumbleRecorder = ControllerRumbleTests.RumbleRecorder()
    let clock: ManualInputClock = ManualInputClock()
    let center: NotificationCenter = NotificationCenter()
    let controller: GameControllerManager = clock.controller(
      rumble: rumble, notificationCenter: center
    )
    controller.attach(game)
    controller.receiveControllerSnapshot(Self.rightHeld)
    game.hardDrop()
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop])
    try await clock.settle { clock.pending == [.milliseconds(167)] }
    try await clock.tick()
    game.hardDrop()
    #expect(rumble.moments == [.hardDrop, .hardDrop])
    controller.receiveControllerSnapshot(.idle)
  }
}
