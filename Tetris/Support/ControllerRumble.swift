//
//  ControllerRumble.swift
//  Tetris
//
//  Created by David Solis on 12/31/26.
//

import CoreHaptics
import Foundation
@preconcurrency import GameController

/// How hard a rumble is, from 0 to 1, and how many seconds it lasts.
private typealias Feel = (strength: Float, duration: TimeInterval)

// Change how each moment feels here
private let lockFeel: Feel = (0.3, 0.06)
private let hardDropFeel: Feel = (0.6, 0.09)
private let singleLineFeel: Feel = (0.6, 0.15)
private let doubleLineFeel: Feel = (0.7, 0.2)
private let tripleLineFeel: Feel = (0.8, 0.25)
private let tetrisFeel: Feel = (1, 0.4)
private let gameOverFeel: Feel = (1, 0.6)

private let clearFeels: [Feel] = [singleLineFeel, doubleLineFeel, tripleLineFeel, tetrisFeel]

/// Rumbles the game controller in use. A controller without rumble does nothing.
@MainActor
internal class ControllerRumble {
  private weak var controller: GCController?
  private var engine: CHHapticEngine?

  private static func feel(of moment: GameMoment) -> Feel {
    switch moment {
    case .clearedRows(let count):
      clearFeels[min(count, clearFeels.count) - 1]

    case .gameOver:
      gameOverFeel

    case .hardDrop:
      hardDropFeel

    case .lock:
      lockFeel
    }
  }

  /// Readies the controller in use, so its first rumble isn't late.
  internal func prepare() {
    let current: GCController? = GCController.current
    guard engine == nil || controller !== current else {
      return
    }
    controller = current
    engine = current?.haptics?.createEngine(withLocality: .default)
    engine?.playsHapticsOnly = true
    engine?.isAutoShutdownEnabled = true
    engine?.start(completionHandler: nil)
  }

  /// Plays one rumble. A newer one plays over one that hasn't ended.
  internal func play(_ moment: GameMoment) {
    guard let engine else {
      return
    }
    let feel: Feel = Self.feel(of: moment)
    let event: CHHapticEvent = CHHapticEvent(
      eventType: .hapticContinuous,
      parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: feel.strength)],
      relativeTime: 0,
      duration: feel.duration
    )
    do {
      let pattern: CHHapticPattern = try CHHapticPattern(events: [event], parameters: [])
      try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
    } catch {
      // The game goes on without this rumble, and the next input readies a new engine
      self.engine = nil
    }
  }

  deinit {
    // The engine stops when it is released.
  }
}
