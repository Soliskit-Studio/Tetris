//
//  TetrisApp.swift
//  Tetris
//
//  Created by David Solis on 6/15/24.
//

import SwiftUI

@main
internal struct TetrisApp: App {
  /// One window, so only one game writes the saved game. iPad is held to one window by
  /// `Info.plist`, which turns off multiple scenes.
  internal var body: some Scene {
    #if os(macOS)
      Window("Tetris", id: "tetris") {
        ContentView()
      }
    #else
      WindowGroup {
        ContentView()
      }
    #endif
  }
}
