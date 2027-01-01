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
  private var engines: [ObjectIdentifier: CHHapticEngine] = [:]
  /// The controllers that played the falling piece.
  private var participants: Set<ObjectIdentifier?> = []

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

  /// The controller played the falling piece, so it should feel it land.
  internal func noteUse(from source: ObjectIdentifier?, in game: GameManager?) {
    guard game?.state == .playing else {
      return
    }
    participants.insert(source)
    if let source {
      prepare(source)
    }
  }

  /// Forgets what the controllers played.
  internal func startOver() {
    participants.removeAll()
  }

  /// A departing controller can't feel anything, but the others still can.
  internal func disconnect(_ source: ObjectIdentifier?) {
    participants.remove(source)
    if let source {
      engines.removeValue(forKey: source)
    }
  }

  /// Rumbles only the controllers that played this piece.
  internal func feel(_ moment: GameMoment) {
    let played: Set<ObjectIdentifier?> = participants
    startOver()
    for source in played {
      play(moment, on: source)
    }
  }

  /// Readies the controller that played the piece, so its first rumble isn't late.
  private func prepare(_ source: ObjectIdentifier) {
    guard engines[source] == nil,
      let controller = GCController.controllers().first(where: { ObjectIdentifier($0) == source }),
      let engine = controller.haptics?.createEngine(withLocality: .default)
    else {
      return
    }
    engines[source] = engine
    engine.playsHapticsOnly = true
    engine.isAutoShutdownEnabled = true
    engine.start(completionHandler: nil)
  }

  /// Plays one rumble. A newer one plays over one that hasn't ended.
  internal func play(_ moment: GameMoment, on source: ObjectIdentifier?) {
    guard let source, let engine = engines[source] else {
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
      engines.removeValue(forKey: source)
    }
  }

  deinit {
    // The engine stops when it is released.
  }
}
