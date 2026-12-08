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

@MainActor
internal class GameControllerManager {
  internal weak var gameManager: GameManager?
  private var movementDirection: Direction?
  private var previousInput: ControllerInput = .idle
  private var movementTask: Task<Void, Never>?
  private var connectionTask: Task<Void, Never>?
  private var softDropTask: Task<Void, Never>?
  private var softDropKeyTask: Task<Void, Never>?

  /// DAS (Delayed Auto Shift) — initial delay before auto-repeat starts.
  private let dasDelay: Duration = .milliseconds(dasDelayMilliseconds)
  /// ARR (Auto Repeat Rate) — interval between repeated moves.
  private let arrInterval: Duration = .milliseconds(arrIntervalMilliseconds)

  internal init(gameManager: GameManager) {
    self.gameManager = gameManager
    setupControllers()
  }

  private func setupControllers() {
    let center: NotificationCenter = NotificationCenter.default
    connectionTask = Task {
      for await notification in center.notifications(named: .GCControllerDidConnect) {
        guard !Task.isCancelled else {
          return
        }
        if let controller = notification.object as? GCController {
          configure(controller: controller)
        }
      }
    }

    for controller in GCController.controllers() {
      configure(controller: controller)
    }
  }

  private func configure(controller: GCController) {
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
      Task { @MainActor [weak self] in
        guard let self else {
          return
        }
        let input: ControllerInput = ControllerInput(
          menuPressed: menuPressed,
          bPressed: bPressed,
          xPressed: xPressed,
          aPressed: aPressed,
          xAxis: xAxis,
          yAxis: yAxis
        )
        processInput(input)
      }
    }
  }

  private func processInput(_ polled: ControllerInput) {
    let input: ControllerInput = polled.newPresses(since: previousInput)
    previousInput = polled
    if input.menuPressed {
      if gameManager?.state == .playing {
        gameManager?.handleAction(.pause)
      } else if gameManager?.state == .paused {
        gameManager?.handleAction(.resume)
      }
    }
    if input.bPressed {
      gameManager?.handleAction(.rotate)
    }
    if input.xPressed {
      gameManager?.handleAction(.hold)
    }

    if input.aPressed {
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

  private func startMoving(_ direction: Direction) {
    guard movementDirection != direction else {
      return
    }
    movementDirection = direction
    movementTask?.cancel()
    let action: PlayerAction = direction == .left ? .moveLeft : .moveRight
    gameManager?.handleAction(action)
    movementTask = Task {
      // DAS: initial delay before auto-repeat
      try? await Task.sleep(for: dasDelay)
      guard !Task.isCancelled else {
        return
      }
      // ARR: fast repeat
      while !Task.isCancelled {
        switch movementDirection {
        case .left:
          gameManager?.handleAction(.moveLeft)

        case .right:
          gameManager?.handleAction(.moveRight)

        case .none:
          break
        }
        try? await Task.sleep(for: arrInterval)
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
        await MainActor.run { [weak self] in
          self?.gameManager?.softDrop()
        }
      }
    }
  }

  private func stopSoftDrop() {
    softDropTask?.cancel()
    softDropTask = nil
  }

  // MARK: - Keyboard/Touch Bridging
  internal func handleKeyDownLeft() { gameManager?.handleAction(.moveLeft) }
  internal func handleKeyDownRight() { gameManager?.handleAction(.moveRight) }
  internal func handleKeyDownRotate() { gameManager?.handleAction(.rotate) }
  internal func handleKeyDownHold() { gameManager?.handleAction(.hold) }
  internal func handleKeyDownHardDrop() { gameManager?.hardDrop() }

  internal func startSoftDropKey() {
    guard softDropKeyTask == nil else {
      return
    }
    softDropKeyTask = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(softDropIntervalMilliseconds))
        await MainActor.run { [weak self] in
          self?.gameManager?.softDrop()
        }
      }
    }
  }

  internal func stopSoftDropKey() {
    softDropKeyTask?.cancel()
    softDropKeyTask = nil
  }

  deinit {
    connectionTask?.cancel()
    movementTask?.cancel()
    softDropTask?.cancel()
    softDropKeyTask?.cancel()
  }
}
