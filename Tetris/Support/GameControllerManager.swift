//
//  GameControllerManager.swift
//  Tetris
//
//  Created by David Solis on 3/21/24.
//

@preconcurrency import GameController

private let stickThreshold: Float = 0.5

/// Routes game controller and keyboard input to one game. The app has one manager,
/// so every controller and the keyboard keep a single input handler however many
/// games or windows exist; the game in the active window receives the input.
@MainActor
internal class GameControllerManager {
  internal static let shared: GameControllerManager = GameControllerManager()

  internal let keyboard: KeyboardInput = KeyboardInput()
  private let held: HeldInput = HeldInput()
  private let rumble: ControllerRumble

  private var lastPhysicalInputs: [ObjectIdentifier?: ControllerInput] = [:]
  private var blockedPhysicalInputs: [ObjectIdentifier?: ControllerInput] = [:]
  private var lastRoutedInputs: [ObjectIdentifier?: ControllerInput] = [:]
  private var lastAxisSource: ObjectIdentifier?

  private var connectionTask: Task<Void, Never>?
  private var disconnectionTask: Task<Void, Never>?

  internal var gameManager: GameManager? { held.game }

  internal init(rumble: ControllerRumble) {
    self.rumble = rumble
    held.onPlay = { game in rumble.noteUse(in: game) }
    setupControllers()
  }

  internal convenience init() {
    self.init(rumble: ControllerRumble())
  }

  /// A manager whose controllers drive `gameManager` from the start.
  internal convenience init(gameManager: GameManager) {
    self.init()
    attach(gameManager)
  }

  nonisolated private static func snapshot(of gamepad: GCExtendedGamepad) -> ControllerInput {
    let xAxis: Float = ControllerInput.dominant(
      gamepad.leftThumbstick.xAxis.value, gamepad.dpad.xAxis.value
    )
    let yAxis: Float = ControllerInput.dominant(
      gamepad.leftThumbstick.yAxis.value, gamepad.dpad.yAxis.value
    )
    return ControllerInput(
      menuPressed: gamepad.buttonMenu.isPressed,
      bPressed: gamepad.buttonB.isPressed,
      xPressed: gamepad.buttonX.isPressed,
      aPressed: gamepad.buttonA.isPressed,
      xAxis: xAxis,
      yAxis: yAxis
    )
  }

  /// Sends controller and keyboard input to `game` from now on. Input held for
  /// the previous game is released first, so it never carries over.
  internal func attach(_ game: GameManager) {
    guard gameManager !== game else {
      return
    }
    releaseHeldInput()
    // An app returning to the foreground may not have seen changes while suspended.
    for controller in GCController.controllers() {
      if let gamepad = controller.extendedGamepad {
        lastPhysicalInputs[ObjectIdentifier(controller)] = Self.snapshot(of: gamepad)
      }
    }
    blockedPhysicalInputs = lastPhysicalInputs
    gameManager?.onMoment = nil
    gameManager?.onPlayReset = nil
    held.game = game
    keyboard.game = game
    rumble.startOver()
    game.onMoment = { [weak self] moment in
      self?.rumble.feel(moment)
    }
    game.onPlayReset = { [weak self] in
      self?.rumble.startOver()
    }
  }

  /// Stops sending input to `game`, if it is the one receiving it.
  internal func detach(_ game: GameManager) {
    guard gameManager === game else {
      return
    }
    releaseHeldInput()
    game.onMoment = nil
    game.onPlayReset = nil
    held.game = nil
    keyboard.game = nil
    rumble.startOver()
  }

  private func releaseHeldInput() {
    lastRoutedInputs.removeAll()
    lastAxisSource = nil
    stopRepeating()
  }

  private func stopRepeating() {
    held.stopMoving()
    held.stopSoftDrop()
  }

  // The listening tasks hold the manager weakly, so a manager that is no
  // longer used is freed and its deinit cancels them
  private func setupControllers() {
    let center: NotificationCenter = NotificationCenter.default
    connectionTask = Task { [weak self] in
      for await notification in center.notifications(named: .GCControllerDidConnect) {
        guard let self, !Task.isCancelled else {
          return
        }
        if let controller = notification.object as? GCController {
          configure(controller: controller)
        }
      }
    }

    disconnectionTask = Task { [weak self] in
      // A controller that disconnects never sends a release, so let go of
      // whatever it was holding
      for await notification in center.notifications(named: .GCControllerDidDisconnect) {
        guard let self, !Task.isCancelled else {
          return
        }
        let controller: GCController? = notification.object as? GCController
        controllerDisconnected(controller.map { ObjectIdentifier($0) })
      }
    }

    for controller in GCController.controllers() {
      configure(controller: controller)
    }
  }

  private func configure(controller: GCController) {
    // Route delivered samples on the main queue without an extra task hop.
    controller.handlerQueue = .main
    let source: ObjectIdentifier = ObjectIdentifier(controller)
    controller.extendedGamepad?.valueChangedHandler = { [weak self] gamepad, _ in
      let input: ControllerInput = Self.snapshot(of: gamepad)
      MainActor.assumeIsolated {
        self?.receiveControllerSnapshot(input, from: source)
      }
    }
  }

  private func controllerDisconnected(_ source: ObjectIdentifier?) {
    if let source {
      lastPhysicalInputs.removeValue(forKey: source)
      blockedPhysicalInputs.removeValue(forKey: source)
      lastRoutedInputs.removeValue(forKey: source)
      if lastAxisSource == source {
        lastAxisSource = nil
        stopRepeating()
      }
    } else {
      lastPhysicalInputs.removeAll()
      blockedPhysicalInputs.removeAll()
      releaseHeldInput()
    }
    rumble.startOver()
  }

  internal func receiveControllerSnapshot(_ input: ControllerInput) {
    receiveControllerSnapshot(input, from: nil)
  }

  /// Records inactive input and only routes controls released after the last handoff.
  internal func receiveControllerSnapshot(
    _ input: ControllerInput, from source: ObjectIdentifier?
  ) {
    lastPhysicalInputs[source] = input
    guard gameManager != nil else {
      return
    }
    let blocked: ControllerInput = (blockedPhysicalInputs[source] ?? .idle)
      .controlsStillHeld(in: input, threshold: stickThreshold)
    blockedPhysicalInputs[source] = blocked
    let routed: ControllerInput = input.removingHeld(blocked, threshold: stickThreshold)
    let previous: ControllerInput = lastRoutedInputs.updateValue(routed, forKey: source) ?? .idle
    lastAxisSource = source
    processInput(routed.newPresses(since: previous))
  }

  private func processInput(_ input: ControllerInput) {
    if input.menuPressed {
      if gameManager?.state == .playing {
        gameManager?.handleAction(.pause)
      } else if gameManager?.state == .paused {
        gameManager?.handleAction(.resume)
      }
    }
    // Each play is noted as it is sent, since a Hold in the same poll starts play over
    if input.bPressed {
      rumble.noteUse(in: gameManager)
      gameManager?.handleAction(.rotate)
    }
    if input.xPressed {
      holdPiece()
    }

    if input.aPressed {
      rumble.noteUse(in: gameManager)
      gameManager?.hardDrop()
    }

    if input.yAxis < -stickThreshold {
      held.startSoftDrop()
    } else {
      held.stopSoftDrop()
    }

    if input.xAxis < -stickThreshold {
      held.startMoving(.left)
    } else if input.xAxis > stickThreshold {
      held.startMoving(.right)
    } else {
      held.stopMoving()
    }
  }

  /// A refused Hold plays nothing, so it does not count.
  private func holdPiece() {
    if gameManager?.canHoldTetromino == true {
      rumble.noteUse(in: gameManager)
    }
    gameManager?.handleAction(.hold)
  }

  deinit {
    connectionTask?.cancel()
    disconnectionTask?.cancel()
  }
}
