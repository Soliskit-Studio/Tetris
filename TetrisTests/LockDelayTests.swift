//
//  LockDelayTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/19/26.
//

import Testing

@testable import Tetris

@Suite("Lock Delay")
@MainActor
internal struct LockDelayTests {
  /// A single-use sleeper that wakes on manual time or task cancellation.
  @MainActor
  internal final class ManualLockSleeper {
    private let request: AsyncStream<Duration>
    private let reportRequest: AsyncStream<Duration>.Continuation
    private let wake: AsyncStream<Void>
    private let wakeSignal: AsyncStream<Void>.Continuation
    private var elapsed: Duration = .zero
    private var deadline: Duration?

    internal var isWaiting: Bool { deadline != nil }

    internal init() {
      (request, reportRequest) =
        AsyncStream<Duration>.makeStream(bufferingPolicy: .bufferingOldest(1))
      (wake, wakeSignal) = AsyncStream<Void>.makeStream()
    }

    internal func sleep(for duration: Duration) async throws {
      deadline = elapsed + duration
      reportRequest.yield(duration)
      reportRequest.finish()
      defer { deadline = nil }
      var result: AsyncStream<Void>.Iterator = wake.makeAsyncIterator()
      _ = await result.next(isolation: #isolation)
      try Task.checkCancellation()
    }

    internal func requestedDuration() async -> Duration? {
      var result: AsyncStream<Duration>.Iterator = request.makeAsyncIterator()
      return await result.next(isolation: #isolation)
    }

    internal func advance(by duration: Duration) {
      elapsed += duration
      if let deadline, elapsed >= deadline {
        self.deadline = nil
        wakeSignal.finish()
      }
    }

    deinit {
      reportRequest.finish()
      wakeSignal.finish()
    }
  }

  private static func manager(using sleeper: ManualLockSleeper) throws -> GameManager {
    let manager: GameManager = GameManager(store: try TestStore.makeStore()) { duration in
      try await sleeper.sleep(for: duration)
    }
    manager.handleAction(.newGame)
    return manager
  }

  private static func waitForLockTask(_ task: Task<Void, Never>) async throws {
    let (completion, signal): (AsyncStream<Void>, AsyncStream<Void>.Continuation) =
      AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingOldest(1))
    let observer: Task<Void, Never> = Task {
      await task.value
      signal.yield(())
      signal.finish()
    }
    defer {
      signal.finish()
      observer.cancel()
      if Task.isCancelled { task.cancel() }
    }
    var result: AsyncStream<Void>.Iterator = completion.makeAsyncIterator()
    guard await result.next(isolation: #isolation) != nil else {
      throw CancellationError()
    }
    try Task.checkCancellation()
  }

  @Test(.timeLimit(.minutes(1)))
  internal func lockDelayLocksTheLandedPiece() async throws {
    let sleeper: ManualLockSleeper = ManualLockSleeper()
    let manager: GameManager = try Self.manager(using: sleeper)
    defer {
      manager.stopGameLoop()
      manager.cancelLockDelay()
    }
    let landedPiece: Tetromino = manager.currentTetromino
    let nextPiece: Tetromino = manager.nextTetrominos[0]
    TestStore.landCurrentPiece(of: manager)
    manager.stopGameLoop()
    let lockTask: Task<Void, Never> = try #require(manager.lockDelayTask)
    let requested: Duration? = await sleeper.requestedDuration()
    try #require(requested == .milliseconds(500))

    sleeper.advance(by: .milliseconds(499))
    #expect(sleeper.isWaiting)
    #expect(TestStore.filledCount(of: manager) == 0)
    #expect(manager.currentTetromino.id == landedPiece.id)

    sleeper.advance(by: .milliseconds(1))
    try await Self.waitForLockTask(lockTask)
    #expect(TestStore.filledCount(of: manager) == 4)
    #expect(manager.currentTetromino.id == nextPiece.id)
  }

  @Test(.timeLimit(.minutes(1)))
  internal func cancellingTheLockDelayLeavesThePieceUnlocked() async throws {
    let sleeper: ManualLockSleeper = ManualLockSleeper()
    let manager: GameManager = try Self.manager(using: sleeper)
    defer {
      manager.stopGameLoop()
      manager.cancelLockDelay()
    }
    let landedPiece: Tetromino = manager.currentTetromino
    TestStore.landCurrentPiece(of: manager)
    manager.stopGameLoop()
    let lockTask: Task<Void, Never> = try #require(manager.lockDelayTask)
    let requested: Duration? = await sleeper.requestedDuration()
    try #require(requested == .milliseconds(500))

    try #require(sleeper.isWaiting)
    manager.cancelLockDelay()
    try await Self.waitForLockTask(lockTask)
    #expect(!sleeper.isWaiting)
    #expect(lockTask.isCancelled)

    sleeper.advance(by: .milliseconds(500))
    #expect(TestStore.filledCount(of: manager) == 0)
    #expect(manager.currentTetromino.id == landedPiece.id)
  }
}
