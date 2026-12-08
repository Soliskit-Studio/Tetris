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
}
