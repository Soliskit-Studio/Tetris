//
//  TestStore.swift
//  TetrisTests
//
//  Created by David Solis on 12/8/26.
//

import Foundation
import Testing

@testable import Tetris

/// Builds game managers that save to their own store, never the real one.
@MainActor
internal enum TestStore {
  internal static func makeManager() throws -> GameManager {
    let suiteName: String = "TetrisTests-\(UUID().uuidString)"
    let store: UserDefaults = try #require(UserDefaults(suiteName: suiteName))
    return GameManager(store: store)
  }

  /// Soft drops the current piece until it rests on something and the lock delay starts.
  internal static func landCurrentPiece(of manager: GameManager) {
    var attempts: Int = 0
    while manager.lockDelayTask == nil, attempts < manager.rows + 1 {
      manager.softDrop()
      attempts += 1
    }
  }
}
