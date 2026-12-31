//
//  GameControllerManager.swift
//  Tetris
//
//  Created by David Solis on 3/21/24.
//

@preconcurrency import GameController

private let stickThreshold: Float = 0.5
private let dasDelayMilliseconds: Int = 167
private let arrIntervalMilliseconds: Int = 33
private let softDropIntervalMilliseconds: Int = 50

/// Routes game controller input to one game. The app has one manager, so
/// every controller keeps a single input handler however many games or
/// windows exist; the game in the active window receives the input.
@MainActor
internal class GameControllerManager {
  internal static let shared: GameControllerManager = GameControllerManager()

  internal private(set) weak var gameManager: GameManager?
  private var movementDirection: Direction?
  private var previousInput: ControllerInput = .idle
  private let rumble: ControllerRumble

  #if os(macOS)
    private var lastPhysicalInput: ControllerInput = .idle
    private var blockedPhysicalInput: ControllerInput = .idle
  #endif

  private var movementTask: Task<Void, Never>?
  private var connectionTask: Task<Void, Never>?
  private var disconnectionTask: Task<Void, Never>?
  private var softDropTask: Task<Void, Never>?

  /// DAS (Delayed Auto Shift) — initial delay before auto-repeat starts.
  private let dasDelay: Duration = .milliseconds(dasDelayMilliseconds)
  /// ARR (Auto Repeat Rate) — interval between repeated moves.
  private let arrInterval: Duration = .milliseconds(arrIntervalMilliseconds)

  internal init(rumble: ControllerRumble) {
    self.rumble = rumble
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

  /// Sends controller input to `game` from now on. Input held for the
  /// previous game is released first, so it never carries over.
  internal func attach(_ game: GameManager) {
    guard gameManager !== game else {
      return
    }
    releaseHeldInput()
    #if os(macOS)
      blockedPhysicalInput = lastPhysicalInput
    #endif
    gameManager?.onMoment = nil
    gameManager?.onPlayReset = nil
    gameManager = game
    rumble.startOver()
    game.onMoment = { [weak self] moment in
      self?.rumble.feel(moment)
    }
    game.onPlayReset = { [weak self] in
      self?.rumble.startOver()
    }
  }

  /// Stops sending controller input to `game`, if it is the one receiving it.
  internal func detach(_ game: GameManager) {
    guard gameManager === game else {
      return
    }
    releaseHeldInput()
    game.onMoment = nil
    game.onPlayReset = nil
    gameManager = nil
    rumble.startOver()
  }

  private func releaseHeldInput() {
    processInput(.idle)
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
      for await _ in center.notifications(named: .GCControllerDidDisconnect) {
        guard let self, !Task.isCancelled else {
          return
        }
        #if os(macOS)
          receiveControllerSnapshot(.idle)
        #else
          processInput(.idle)
        #endif
        rumble.startOver()
      }
    }

    for controller in GCController.controllers() {
      configure(controller: controller)
    }
  }

  private func configure(controller: GCController) {
    #if os(macOS)
      // Route delivered samples on the main queue without our own extra task hop.
      controller.handlerQueue = .main
    #endif
    controller.extendedGamepad?.valueChangedHandler = { [weak self] gamepad, _ in
      let menuPressed: Bool = gamepad.buttonMenu.isPressed
      let bPressed: Bool = gamepad.buttonB.isPressed
      let xPressed: Bool = gamepad.buttonX.isPressed
      let aPressed: Bool = gamepad.buttonA.isPressed
      let xAxis: Float = ControllerInput.dominant(
        gamepad.leftThumbstick.xAxis.value,
        gamepad.dpad.xAxis.value
      )
      let yAxis: Float = ControllerInput.dominant(
        gamepad.leftThumbstick.yAxis.value,
        gamepad.dpad.yAxis.value
      )
      let input: ControllerInput = ControllerInput(
        menuPressed: menuPressed,
        bPressed: bPressed,
        xPressed: xPressed,
        aPressed: aPressed,
        xAxis: xAxis,
        yAxis: yAxis
      )
      #if os(macOS)
        MainActor.assumeIsolated {
          self?.receiveControllerSnapshot(input)
        }
      #else
        Task { @MainActor [weak self] in
          self?.processInput(input)
        }
      #endif
    }
  }

  #if os(macOS)
    /// Records inactive input and only routes controls released after the last handoff.
    internal func receiveControllerSnapshot(_ input: ControllerInput) {
      lastPhysicalInput = input
      guard gameManager != nil else {
        return
      }
      blockedPhysicalInput = blockedPhysicalInput.controlsStillHeld(
        in: input, threshold: stickThreshold
      )
      processInput(input.removingHeld(blockedPhysicalInput, threshold: stickThreshold))
    }
  #endif

  internal func processInput(_ polled: ControllerInput) {
    let input: ControllerInput = polled.newPresses(since: previousInput)
    previousInput = polled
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
      startSoftDrop()
    } else {
      stopSoftDrop()
    }

    if input.xAxis < -stickThreshold {
      startMoving(.left)
    } else if input.xAxis > stickThreshold {
      startMoving(.right)
    } else {
      stopMoving()
    }
  }

  /// A refused Hold plays nothing, so it does not count.
  private func holdPiece() {
    if gameManager?.canHoldTetromino == true {
      rumble.noteUse(in: gameManager)
    }
    gameManager?.handleAction(.hold)
  }

  private func move(_ action: PlayerAction) {
    rumble.noteUse(in: gameManager)
    gameManager?.handleAction(action)
  }

  private func softDropOnce() {
    rumble.noteUse(in: gameManager)
    gameManager?.softDrop()
  }

  private func startMoving(_ direction: Direction) {
    guard movementDirection != direction else {
      return
    }
    movementDirection = direction
    movementTask?.cancel()
    let action: PlayerAction = direction == .left ? .moveLeft : .moveRight
    move(action)
    let repeatDelay: Duration = dasDelay
    let repeatInterval: Duration = arrInterval
    movementTask = Task { [weak self] in
      // DAS: initial delay before auto-repeat
      try? await Task.sleep(for: repeatDelay)
      guard !Task.isCancelled else {
        return
      }
      // ARR: fast repeat
      while !Task.isCancelled {
        guard let self else {
          return
        }
        switch movementDirection {
        case .left:
          move(.moveLeft)

        case .right:
          move(.moveRight)

        case .none:
          break
        }
        try? await Task.sleep(for: repeatInterval)
        guard !Task.isCancelled else {
          return
        }
      }
    }
  }

  private func stopMoving() {
    movementTask?.cancel()
    movementTask = nil
    movementDirection = nil
  }

  private func startSoftDrop() {
    guard softDropTask == nil else {
      return
    }
    softDropTask = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(softDropIntervalMilliseconds))
        guard !Task.isCancelled else {
          return
        }
        self?.softDropOnce()
      }
    }
  }

  private func stopSoftDrop() {
    guard let softDropTask else {
      return
    }
    softDropTask.cancel()
    self.softDropTask = nil
    gameManager?.endSoftDrop()
  }

  deinit {
    connectionTask?.cancel()
    disconnectionTask?.cancel()
    movementTask?.cancel()
    softDropTask?.cancel()
  }
}
