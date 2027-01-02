//
//  ManualInputClock.swift
//  TetrisTests
//
//  Created by David Solis on 1/1/27.
//

import Foundation
import GameController

@testable import Tetris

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
