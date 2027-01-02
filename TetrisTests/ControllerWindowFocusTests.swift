//
//  ControllerWindowFocusTests.swift
//  TetrisTests
//
//  Created by David Solis on 12/20/26.
//

#if os(macOS)
  import AppKit
  import Carbon
  import GameController
  import SwiftUI
  import Testing

  @testable import Tetris

  @Suite("Controller Window Focus", .serialized)
  @MainActor
  internal struct ControllerWindowFocusTests {
    private static let menu: ControllerInput = ControllerInput(
      menuPressed: true,
      bPressed: false,
      xPressed: false,
      aPressed: false,
      xAxis: 0,
      yAxis: 0
    )
    private static let right: ControllerInput = ControllerInput(
      menuPressed: false,
      bPressed: false,
      xPressed: false,
      aPressed: false,
      xAxis: 1,
      yAxis: 0
    )
    private static let focusTimeout: Duration = .seconds(5)
    private static let focusPollInterval: Duration = .milliseconds(20)
    private static let repeatWitness: Duration = .milliseconds(400)
    private static let firstOrigin: CGPoint = CGPoint(x: 60, y: 140)
    private static let secondOrigin: CGPoint = CGPoint(x: 400, y: 140)
    private static let unfocusedOrigin: CGPoint = CGPoint(x: 230, y: 360)
    private static let windowSize: CGSize = CGSize(width: 240, height: 180)

    @Test
    internal func onlyMappedPhysicalKeysCanBeTaken() {
      #expect(ControllerWindowFocus.gameKey(for: Int(kVK_Tab)) == nil)
      #expect(ControllerWindowFocus.gameKey(for: Int(kVK_ANSI_Z)) == nil)
      #expect(ControllerWindowFocus.gameKey(for: Int(kVK_LeftArrow)) == .leftArrow)
      #expect(ControllerWindowFocus.gameKey(for: Int(kVK_Return)) == .returnOrEnter)
    }

    @Test
    internal func controllerFollowsTwoVisibleKeyWindowsAndStopsOnClose() async throws {
      let first: GameManager = try TestStore.makeManager()
      let second: GameManager = try TestStore.makeManager()
      let firstWindow: NSWindow = makeWindow(for: first, origin: Self.firstOrigin)
      let secondWindow: NSWindow = makeWindow(for: second, origin: Self.secondOrigin)
      let nonGameWindow: NSWindow = makeWindow(for: nil, origin: Self.unfocusedOrigin)
      let controller: GameControllerManager = .shared
      defer {
        controller.receiveControllerSnapshot(.idle)
        firstWindow.close()
        secondWindow.close()
        nonGameWindow.close()
        first.stopGameLoop()
        second.stopGameLoop()
      }

      controller.receiveControllerSnapshot(.idle)
      NSApplication.shared.activate()
      secondWindow.orderFront(nil)
      try await focus(firstWindow, for: first, controller: controller)
      first.handleAction(.newGame)
      try #require(firstWindow.isVisible && secondWindow.isVisible)
      try await checkHeldHandoff(first, second, secondWindow, controller: controller)
      try await checkMenuHandoff(first, second, firstWindow, controller: controller)

      try await focus(nonGameWindow, for: nil, controller: controller)
      controller.receiveControllerSnapshot(Self.menu)
      #expect(first.state == .paused)
      #expect(second.state == .paused)
      controller.receiveControllerSnapshot(.idle)
      try await focus(firstWindow, for: first, controller: controller)

      firstWindow.close()
      try #require(!firstWindow.isVisible && !firstWindow.isKeyWindow)
      #expect(controller.gameManager !== first)
      try await focus(secondWindow, for: second, controller: controller)
      controller.receiveControllerSnapshot(Self.menu)
      #expect(second.state == .playing)
      #expect(first.state == .paused)
    }

    @Test
    internal func closingAWindowPausesAndSavesItsGame() async throws {
      let game: GameManager = try TestStore.makeManager()
      game.handleAction(.newGame)
      let window: NSWindow = makeWindow(for: game, origin: Self.unfocusedOrigin)
      defer {
        window.close()
        game.stopGameLoop()
      }
      window.orderFront(nil)
      let content: NSView = try #require(window.contentView)
      let clock: ContinuousClock = ContinuousClock()
      let deadline: ContinuousClock.Instant = clock.now + Self.focusTimeout
      while clock.now < deadline, !hasFocusObserver(content) {
        try await Task.sleep(for: Self.focusPollInterval)
      }
      try #require(hasFocusObserver(content), "The window never built its focus observer.")
      try #require(game.state == .playing)
      try #require(!game.isSessionSaved)

      window.close()

      #expect(game.state == .paused)
      #expect(game.isSessionSaved)
      #expect(game.store.data(forKey: "savedGameSession") != nil)
    }

    private func hasFocusObserver(_ view: NSView) -> Bool {
      view is ControllerWindowFocus.ObserverView || view.subviews.contains { hasFocusObserver($0) }
    }

    private func makeWindow(for game: GameManager?, origin: CGPoint) -> NSWindow {
      let window: NSWindow = NSWindow(
        contentRect: CGRect(origin: origin, size: Self.windowSize),
        styleMask: [.titled, .closable],
        backing: .buffered,
        defer: false
      )
      window.isReleasedWhenClosed = false
      if let game {
        window.contentView = NSHostingView(rootView: ContentView(gameManager: game))
      } else {
        window.contentView = NSView()
      }
      return window
    }

    private func focus(
      _ window: NSWindow,
      for game: GameManager?,
      controller: GameControllerManager
    ) async throws {
      window.makeKeyAndOrderFront(nil)
      let clock: ContinuousClock = ContinuousClock()
      let deadline: ContinuousClock.Instant = clock.now + Self.focusTimeout
      while clock.now < deadline, !window.isKeyWindow || controller.gameManager !== game {
        try await Task.sleep(for: Self.focusPollInterval)
      }
      try #require(NSApplication.shared.isActive, "The hosted test never acquired desktop focus.")
      try #require(window.isKeyWindow, "AppKit did not make the requested window key.")
      try #require(controller.gameManager === game, "The controller did not follow key focus.")
    }

    private func checkHeldHandoff(
      _ first: GameManager,
      _ second: GameManager,
      _ secondWindow: NSWindow,
      controller: GameControllerManager
    ) async throws {
      let firstColumn: Int = first.currentTetromino.position.column
      controller.receiveControllerSnapshot(Self.right)
      #expect(first.currentTetromino.position.column == firstColumn + 1)
      try await focus(secondWindow, for: second, controller: controller)
      second.handleAction(.newGame)
      let secondColumn: Int = second.currentTetromino.position.column
      controller.receiveControllerSnapshot(Self.right)
      try await Task.sleep(for: Self.repeatWitness)
      #expect(first.currentTetromino.position.column == firstColumn + 1)
      #expect(second.currentTetromino.position.column == secondColumn)
      controller.receiveControllerSnapshot(.idle)
      controller.receiveControllerSnapshot(Self.right)
      #expect(second.currentTetromino.position.column == secondColumn + 1)
      controller.receiveControllerSnapshot(.idle)
    }

    private func checkMenuHandoff(
      _ first: GameManager,
      _ second: GameManager,
      _ firstWindow: NSWindow,
      controller: GameControllerManager
    ) async throws {
      first.handleAction(.pause)
      second.handleAction(.pause)
      controller.receiveControllerSnapshot(Self.menu)
      #expect(second.state == .playing)
      #expect(first.state == .paused)
      try await focus(firstWindow, for: first, controller: controller)
      controller.receiveControllerSnapshot(Self.menu)
      #expect(first.state == .paused)
      controller.receiveControllerSnapshot(.idle)
      controller.receiveControllerSnapshot(Self.menu)
      #expect(first.state == .playing)
      first.handleAction(.pause)
      second.handleAction(.pause)
      controller.receiveControllerSnapshot(.idle)
    }
  }
#endif
