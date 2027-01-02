//
//  OpenGames.swift
//  Tetris
//
//  Created by David Solis on 1/1/27.
//

/// Gives the game in each open window a saved game of its own. A window takes the first
/// one no other window is using, so a saved game waits for the next window.
@MainActor
internal struct OpenGames {
  private struct Place {
    weak var game: GameManager?
  }

  internal static var shared: Self = Self()

  private var places: [Place] = []

  internal mutating func open(_ game: GameManager) {
    guard !places.contains(where: { $0.game === game }) else {
      return
    }
    let index: Int = places.firstIndex { $0.game == nil } ?? places.count
    if index == places.count {
      places.append(Place())
    }
    places[index].game = game
    game.useSavedGame(index + 1)
  }

  /// Pauses and saves a game in progress before another window can take its place.
  internal mutating func close(_ game: GameManager) {
    game.pauseForBackground()
    for index in places.indices where places[index].game === game {
      places[index].game = nil
    }
  }
}
