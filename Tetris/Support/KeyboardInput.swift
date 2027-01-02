//
//  KeyboardInput.swift
//  Tetris
//
//  Created by David Solis on 1/1/27.
//

@preconcurrency import GameController

/// Plays one game from a keyboard, on iPhone, iPad and Mac.
///
/// Keys are known by their place on the keyboard, so W, A, S and D keep their shape on every
/// layout. A held key repeats at the game's own pace, not the keyboard's.
@MainActor
internal class KeyboardInput {
  private static let directions: [GCKeyCode: Direction] = [
    .keyA: .left,
    .keyD: .right,
    .leftArrow: .left,
    .rightArrow: .right,
  ]
  private static let softDropKeys: Set<GCKeyCode> = [.downArrow, .keyS]
  private static let actions: [GCKeyCode: PlayerAction] = [
    .escape: .pause,
    .keyC: .continueGame,
    .keyH: .hold,
    .keyP: .pause,
    .keyW: .rotate,
    .keypadEnter: .newGame,
    .returnOrEnter: .newGame,
    .spacebar: .drop,
    .upArrow: .rotate,
  ]
  private static let shortcutKeys: Set<GCKeyCode> = [
    .leftAlt, .leftControl, .leftGUI, .rightAlt, .rightControl, .rightGUI,
  ]

  private let held: HeldInput
  private var heldShortcutKeys: Set<GCKeyCode> = []
  /// The held move keys, oldest first. The newest one moves the piece.
  private var heldDirectionKeys: [GCKeyCode] = []
  private var heldSoftDropKeys: Set<GCKeyCode> = []
  private var blockedPieceKeys: Set<GCKeyCode> = []
  private var connectionTask: Task<Void, Never>?
  private var disconnectionTask: Task<Void, Never>?

  /// Lets the Mac keep its focused controls and text fields on the standard key path.
  internal var allowsKey: ((GCKeyCode) -> Bool)? {
    didSet { releaseUnavailableKeys() }
  }

  internal var game: GameManager? {
    get { held.game }
    set {
      releaseAllKeys()
      allowsKey = nil
      held.game?.onLeavingPlay = nil
      held.game = newValue
      newValue?.onLeavingPlay = { [weak self] in self?.releasePieceKeys() }
    }
  }

  /// Tests pass their own held input, so its repeats happen when they say.
  internal init(held: HeldInput) {
    self.held = held
    setupKeyboard()
  }

  internal convenience init() {
    self.init(held: HeldInput())
  }

  /// Whether the game handles this key in its current state.
  internal static func plays(_ key: GCKeyCode, in game: GameManager) -> Bool {
    switch game.state {
    case .playing:
      directions[key] != nil || softDropKeys.contains(key)
        || (actions[key] != nil && actions[key] != .newGame && actions[key] != .continueGame)

    case .paused:
      actions[key] == .pause

    case .gameOver:
      actions[key] == .newGame || (actions[key] == .continueGame && game.isSessionSaved)
    }
  }

  // The listening tasks hold the keyboard input weakly, so it is freed once unused
  private func setupKeyboard() {
    let center: NotificationCenter = NotificationCenter.default
    connectionTask = Task { [weak self] in
      for await _ in center.notifications(named: .GCKeyboardDidConnect) {
        guard let self, !Task.isCancelled else {
          return
        }
        listenToKeyboard()
      }
    }

    disconnectionTask = Task { [weak self] in
      for await _ in center.notifications(named: .GCKeyboardDidDisconnect) {
        guard let self, !Task.isCancelled else {
          return
        }
        releaseAllKeys()
      }
    }

    listenToKeyboard()
  }

  private func listenToKeyboard() {
    // One keyboard stands for all that are connected
    let keyboard: GCKeyboard? = GCKeyboard.coalesced
    keyboard?.handlerQueue = .main
    keyboard?.keyboardInput?.keyChangedHandler = { [weak self] _, _, key, isPressed in
      MainActor.assumeIsolated {
        self?.keyChanged(key, isPressed: isPressed)
      }
    }
  }

  internal func keyChanged(_ key: GCKeyCode, isPressed: Bool) {
    if isPressed {
      press(key)
    } else {
      release(key)
    }
  }

  /// Changing focus also releases any repeating keys the focused control now owns.
  internal func releaseUnavailableKeys() {
    guard let allowsKey else {
      return
    }
    let unavailableDirections: [GCKeyCode] = heldDirectionKeys.filter { !allowsKey($0) }
    let unavailableDrops: Set<GCKeyCode> = heldSoftDropKeys.filter { !allowsKey($0) }
    blockedPieceKeys.formUnion(unavailableDirections)
    blockedPieceKeys.formUnion(unavailableDrops)
    heldDirectionKeys.removeAll { blockedPieceKeys.contains($0) }
    heldSoftDropKeys.subtract(blockedPieceKeys)
    followHeldKeys()
  }

  private func press(_ key: GCKeyCode) {
    if Self.shortcutKeys.contains(key) {
      heldShortcutKeys.insert(key)
    }
    guard heldShortcutKeys.isEmpty, let game, !blockedPieceKeys.contains(key) else {
      return
    }
    guard allowsKey?(key) != false else {
      if Self.directions[key] != nil || Self.softDropKeys.contains(key) {
        blockedPieceKeys.insert(key)
      }
      return
    }
    if let action = Self.actions[key] {
      game.handlePress(of: action)
    } else if game.state == .playing {
      holdPieceKey(key, in: game)
    }
  }

  private func holdPieceKey(_ key: GCKeyCode, in game: GameManager) {
    if Self.directions[key] != nil {
      heldDirectionKeys.append(key)
    } else if Self.softDropKeys.contains(key) {
      heldSoftDropKeys.insert(key)
      // One row at once, then more while the key is held
      game.softDrop()
    }
    followHeldKeys()
  }

  private func release(_ key: GCKeyCode) {
    heldShortcutKeys.remove(key)
    blockedPieceKeys.remove(key)
    heldDirectionKeys.removeAll { $0 == key }
    heldSoftDropKeys.remove(key)
    followHeldKeys()
  }

  private func releasePieceKeys() {
    heldDirectionKeys.removeAll()
    heldSoftDropKeys.removeAll()
    followHeldKeys()
  }

  private func releaseAllKeys() {
    heldShortcutKeys.removeAll()
    blockedPieceKeys.removeAll()
    releasePieceKeys()
  }

  private func followHeldKeys() {
    if let key = heldDirectionKeys.last, let direction = Self.directions[key] {
      held.startMoving(direction)
    } else {
      held.stopMoving()
    }
    if heldSoftDropKeys.isEmpty {
      held.stopSoftDrop()
    } else {
      held.startSoftDrop()
    }
  }

  deinit {
    connectionTask?.cancel()
    disconnectionTask?.cancel()
  }
}
