//
//  KeyboardInputTests.swift
//  TetrisTests
//
//  Created by David Solis on 1/1/27.
//

import Foundation
import GameController
import Testing

@testable import Tetris

/// Long enough for auto-repeat to have moved a held piece several columns.
private let autoRepeatWaitMilliseconds: Int = 400

@Suite("Keyboard Input")
@MainActor
internal struct KeyboardInputTests {
  /// A new game with a keyboard to play it.
  private static func makeGame() throws -> (game: GameManager, keyboard: KeyboardInput) {
    let game: GameManager = try TestStore.makeManager()
    game.handleAction(.newGame)
    let keyboard: KeyboardInput = KeyboardInput()
    keyboard.game = game
    return (game, keyboard)
  }

  private static func waitForAutoRepeat() async throws {
    try await Task.sleep(for: .milliseconds(autoRepeatWaitMilliseconds))
  }

  // MARK: - What each key does

  @Test(arguments: [(GCKeyCode.keyA, -1), (.leftArrow, -1), (.keyD, 1), (.rightArrow, 1)])
  internal func aMoveKeyMovesOneColumnAtOnce(key: GCKeyCode, columns: Int) throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    let column: Int = game.currentTetromino.position.column
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.currentTetromino.position.column == column + columns)
  }

  @Test(arguments: [GCKeyCode.keyW, .upArrow])
  internal func aRotateKeyRotates(key: GCKeyCode) throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    game.currentTetromino = TetrominoFactory.allPieces()[2]
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.currentTetromino.rotationState == 1)
  }

  @Test(arguments: [GCKeyCode.keyS, .downArrow])
  internal func aSoftDropKeyDropsOneRowAtOnce(key: GCKeyCode) throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.currentTetromino.position.row == 1)
    #expect(game.hasFastGravityTick)
    keyboard.keyChanged(key, isPressed: false)
    #expect(!game.hasFastGravityTick)
  }

  @Test
  internal func spaceHardDrops() throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(.spacebar, isPressed: true)
    #expect(TestStore.filledCount(of: game) == 4)
  }

  @Test
  internal func hHolds() throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    let piece: Tetromino = game.currentTetromino
    keyboard.keyChanged(.keyH, isPressed: true)
    #expect(game.heldTetromino?.id == piece.id)
  }

  @Test(arguments: [GCKeyCode.keyP, .escape])
  internal func aPauseKeyPausesAndResumes(key: GCKeyCode) throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.state == .paused)
    keyboard.keyChanged(key, isPressed: false)
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.state == .playing)
  }

  @Test(arguments: [GCKeyCode.returnOrEnter, .keypadEnter])
  internal func returnStartsANewGameOnlyOnceTheGameIsOver(key: GCKeyCode) throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    let piece: Tetromino = game.currentTetromino
    keyboard.keyChanged(key, isPressed: true)
    game.handleAction(.pause)
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.state == .paused)
    #expect(game.currentTetromino.id == piece.id)
    game.state = .gameOver
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.state == .playing)
    #expect(game.currentTetromino.id != piece.id)
  }

  @Test
  internal func cContinuesASavedGameOnlyOnceTheGameIsOver() throws {
    let (saved, _): (GameManager, KeyboardInput) = try Self.makeGame()
    saved.handleAction(.pause)
    let game: GameManager = GameManager(store: saved.store)
    let keyboard: KeyboardInput = KeyboardInput()
    keyboard.game = game
    keyboard.keyChanged(.keyC, isPressed: true)
    #expect(game.state == .paused)
    #expect(game.currentTetromino == saved.currentTetromino)
    game.handleAction(.resume)
    keyboard.keyChanged(.keyC, isPressed: true)
    #expect(game.state == .playing)
  }

  @Test(arguments: [GCKeyCode.leftGUI, .rightGUI, .leftControl, .leftAlt])
  internal func shortcutsAreLeftAlone(modifier: GCKeyCode) throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(modifier, isPressed: true)
    keyboard.keyChanged(.keyH, isPressed: true)
    #expect(game.heldTetromino == nil)
    keyboard.keyChanged(modifier, isPressed: false)
    keyboard.keyChanged(.keyH, isPressed: true)
    #expect(game.heldTetromino != nil)
  }

  @Test
  internal func aFocusedControlCanKeepItsKeys() throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.allowsKey = { $0 != .spacebar }
    keyboard.keyChanged(.spacebar, isPressed: true)
    keyboard.keyChanged(.spacebar, isPressed: false)
    #expect(TestStore.filledCount(of: game) == 0)
    keyboard.allowsKey = nil
    keyboard.keyChanged(.spacebar, isPressed: true)
    #expect(TestStore.filledCount(of: game) == 4)
  }

  @Test(arguments: [GCKeyCode.rightArrow, .downArrow])
  internal func focusingAControlLetsGoOfARepeatingKey(key: GCKeyCode) async throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(key, isPressed: true)
    keyboard.allowsKey = { $0 != key }
    let position: Position = game.currentTetromino.position
    #expect(!game.hasFastGravityTick)
    game.stopGameLoop()
    try await Self.waitForAutoRepeat()
    #expect(game.currentTetromino.position == position)
    keyboard.allowsKey = nil
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.currentTetromino.position == position)
    keyboard.keyChanged(key, isPressed: false)
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.currentTetromino.position != position)
  }

  // MARK: - Held keys

  @Test(.timeLimit(.minutes(1)))
  internal func aHeldMoveKeyRepeatsUntilItIsReleased() async throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    let column: Int = game.currentTetromino.position.column
    keyboard.keyChanged(.keyA, isPressed: true)
    try await TestStore.wait { game.currentTetromino.position.column < column - 1 }
    keyboard.keyChanged(.keyA, isPressed: false)
    keyboard.keyChanged(.keyD, isPressed: true)
    keyboard.keyChanged(.keyD, isPressed: false)
    let released: Int = game.currentTetromino.position.column
    try await Self.waitForAutoRepeat()
    #expect(game.currentTetromino.position.column == released)
  }

  @Test
  internal func theNewestMoveKeyWinsAndReleasingItGoesBack() throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    let column: Int = game.currentTetromino.position.column
    keyboard.keyChanged(.keyA, isPressed: true)
    keyboard.keyChanged(.rightArrow, isPressed: true)
    #expect(game.currentTetromino.position.column == column)
    keyboard.keyChanged(.rightArrow, isPressed: false)
    #expect(game.currentTetromino.position.column == column - 1)
  }

  @Test
  internal func aHeldSoftDropKeyKeepsDropping() async throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(.keyS, isPressed: true)
    try await Self.waitForAutoRepeat()
    // One soft drop alone would be back to normal gravity by now
    #expect(game.hasFastGravityTick)
  }

  @Test(arguments: [GCKeyCode.keyD, .keyS])
  internal func aKeyHeldIntoAPauseDoesNothingUntilPressedAgain(key: GCKeyCode) async throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(key, isPressed: true)
    game.handleAction(.pause)
    let position: Position = game.currentTetromino.position
    game.handleAction(.resume)
    try await Self.waitForAutoRepeat()
    #expect(game.currentTetromino.position == position)
    keyboard.keyChanged(key, isPressed: false)
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.currentTetromino.position != position)
  }

  @Test(arguments: [GCKeyCode.keyD, .keyS])
  internal func aKeyHeldThroughGameOverDoesNotPlayTheNewGame(key: GCKeyCode) async throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(key, isPressed: true)
    game.state = .gameOver
    keyboard.keyChanged(.returnOrEnter, isPressed: true)
    let position: Position = game.currentTetromino.position
    try await Self.waitForAutoRepeat()
    #expect(game.currentTetromino.position == position)
    keyboard.keyChanged(key, isPressed: false)
    keyboard.keyChanged(key, isPressed: true)
    #expect(game.currentTetromino.position != position)
  }

  // MARK: - Which game the keyboard plays

  @Test
  internal func theKeyboardPlaysTheGameInTheActiveWindow() async throws {
    let (first, _): (GameManager, KeyboardInput) = try Self.makeGame()
    let (second, _): (GameManager, KeyboardInput) = try Self.makeGame()
    let manager: GameControllerManager = GameControllerManager(gameManager: first)
    manager.keyboard.keyChanged(.keyD, isPressed: true)
    let firstColumn: Int = first.currentTetromino.position.column
    let secondColumn: Int = second.currentTetromino.position.column
    manager.attach(second)
    try await Self.waitForAutoRepeat()
    #expect(first.currentTetromino.position.column == firstColumn)
    #expect(second.currentTetromino.position.column == secondColumn)
    manager.keyboard.keyChanged(.keyD, isPressed: true)
    #expect(second.currentTetromino.position.column == secondColumn + 1)
    manager.detach(second)
    manager.keyboard.keyChanged(.spacebar, isPressed: true)
    #expect(TestStore.filledCount(of: second) == 0)
  }

  @Test
  internal func aShortcutLeftHeldInAnotherAppIsForgotten() throws {
    let (game, keyboard): (GameManager, KeyboardInput) = try Self.makeGame()
    keyboard.keyChanged(.leftGUI, isPressed: true)
    keyboard.game = nil
    keyboard.game = game
    keyboard.keyChanged(.spacebar, isPressed: true)
    #expect(TestStore.filledCount(of: game) == 4)
  }
}
