//
//  GameControllerManager.swift
//  Tetris
//
//  Created by David Solis on 3/21/24.
//

@preconcurrency import GameController

private let stickThreshold: Float = 0.5

/// Routes game controller and keyboard input to one game. The app has one manager,
/// so every controller and the keyboard keep a single input handler; the game in the
/// app's window receives the input while that window is active.
@MainActor
internal class GameControllerManager {
  internal static let shared: GameControllerManager = GameControllerManager()

  internal let keyboard: KeyboardInput = KeyboardInput()
  private let held: HeldInput
  private let rumble: ControllerRumble

  private var lastPhysicalInputs: [ObjectIdentifier?: ControllerInput] = [:]
  private var blockedPhysicalInputs: [ObjectIdentifier?: ControllerInput] = [:]
  private var lastRoutedInputs: [ObjectIdentifier?: ControllerInput] = [:]
  /// Each axis follows the most recently engaged controller still holding it.
  private var moveSources: [ObjectIdentifier?] = []
  private var dropSources: [ObjectIdentifier?] = []

  private var connectionTask: Task<Void, Never>?
  private var disconnectionTask: Task<Void, Never>?

  internal var gameManager: GameManager? { held.game }

  /// Tests pass their own held input, so its repeats happen when they say.
  internal init(rumble: ControllerRumble, notificationCenter: NotificationCenter, held: HeldInput) {
    self.rumble = rumble
    self.held = held
    held.onMove = { [weak self] game in
      if let self, let owner = moveSources.last {
        rumble.noteUse(from: owner, in: game)
      }
    }
    held.onSoftDrop = { [weak self] game in
      if let self, let owner = dropSources.last {
        rumble.noteUse(from: owner, in: game)
      }
    }
    setupControllers(in: notificationCenter)
  }

  internal convenience init(rumble: ControllerRumble, notificationCenter: NotificationCenter) {
    self.init(rumble: rumble, notificationCenter: notificationCenter, held: HeldInput())
  }

  internal convenience init(rumble: ControllerRumble) {
    self.init(rumble: rumble, notificationCenter: .default)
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
    let releaseKeys: (() -> Void)? = game.onLeavingPlay
    game.onLeavingPlay = { [weak self] in
      releaseKeys?()
      self?.blockHeldControls()
    }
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

  /// Lets go of everything held. Each control has to be released before it plays again.
  private func blockHeldControls() {
    releaseHeldInput()
    blockedPhysicalInputs = lastPhysicalInputs
  }

  private func releaseHeldInput() {
    lastRoutedInputs.removeAll()
    moveSources.removeAll()
    dropSources.removeAll()
    followHeldAxes()
  }

  // The listening tasks hold the manager weakly, so a manager that is no
  // longer used is freed and its deinit cancels them
  private func setupControllers(in center: NotificationCenter) {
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
    guard let gamepad = controller.extendedGamepad else {
      return
    }
    controller.handlerQueue = .main
    let source: ObjectIdentifier = ObjectIdentifier(controller)
    registerController(Self.snapshot(of: gamepad), from: source)
    gamepad.valueChangedHandler = { [weak self] gamepad, _ in
      let input: ControllerInput = Self.snapshot(of: gamepad)
      MainActor.assumeIsolated {
        self?.receiveControllerSnapshot(input, from: source)
      }
    }
  }

  /// Establish a baseline without playing anything or replacing a live controller's history.
  internal func registerController(_ input: ControllerInput, from source: ObjectIdentifier) {
    guard lastPhysicalInputs[source] == nil else {
      return
    }
    lastPhysicalInputs[source] = input
    blockedPhysicalInputs[source] = input
  }

  internal func controllerDisconnected(_ source: ObjectIdentifier?) {
    lastPhysicalInputs.removeValue(forKey: source)
    blockedPhysicalInputs.removeValue(forKey: source)
    lastRoutedInputs.removeValue(forKey: source)
    moveSources.removeAll { $0 == source }
    dropSources.removeAll { $0 == source }
    rumble.disconnect(source)
    followHeldAxes()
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
    playButtons(routed.newPresses(since: previous), from: source)
    // As with the keyboard, a direction held outside play does nothing until it is let go.
    guard gameManager?.state == .playing else {
      blockHeldControls()
      return
    }
    updateHeldAxes(routed, since: previous, from: source)
  }

  private func playButtons(_ input: ControllerInput, from source: ObjectIdentifier?) {
    if input.menuPressed {
      if gameManager?.state == .playing {
        gameManager?.handleAction(.pause)
      } else if gameManager?.state == .paused {
        gameManager?.handleAction(.resume)
      }
    }
    // Each play is noted as it is sent, since a Hold in the same poll starts play over
    if input.bPressed {
      rumble.noteUse(from: source, in: gameManager)
      gameManager?.handleAction(.rotate)
    }
    if input.xPressed {
      holdPiece(from: source)
    }

    if input.aPressed {
      rumble.noteUse(from: source, in: gameManager)
      gameManager?.hardDrop()
    }
  }

  private func updateHeldAxes(
    _ input: ControllerInput, since previous: ControllerInput, from source: ObjectIdentifier?
  ) {
    let direction: Direction? = input.moveDirection(threshold: stickThreshold)
    if direction != previous.moveDirection(threshold: stickThreshold) {
      moveSources.removeAll { $0 == source }
      if direction != nil {
        moveSources.append(source)
      }
    }
    let isDropping: Bool = input.yAxis < -stickThreshold
    if isDropping != (previous.yAxis < -stickThreshold) {
      dropSources.removeAll { $0 == source }
      if isDropping {
        dropSources.append(source)
      }
    }
    followHeldAxes()
  }

  private func followHeldAxes() {
    let direction: Direction? = moveSources.last.flatMap { owner in
      lastRoutedInputs[owner]?.moveDirection(threshold: stickThreshold)
    }
    if let direction {
      held.startMoving(direction)
    } else {
      held.stopMoving()
    }
    if dropSources.isEmpty {
      held.stopSoftDrop()
    } else {
      held.startSoftDrop()
    }
  }

  /// A refused Hold plays nothing, so it does not count.
  private func holdPiece(from source: ObjectIdentifier?) {
    if gameManager?.canHoldTetromino == true {
      rumble.noteUse(from: source, in: gameManager)
    }
    gameManager?.handleAction(.hold)
  }

  deinit {
    connectionTask?.cancel()
    disconnectionTask?.cancel()
  }
}
