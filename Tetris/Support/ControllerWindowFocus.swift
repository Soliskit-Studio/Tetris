//
//  ControllerWindowFocus.swift
//  Tetris
//
//  Created by David Solis on 12/20/26.
//

#if os(macOS)
  import AppKit
  import Carbon
  import GameController
  import SwiftUI

  /// Routes controller and keyboard input to this game only while its Mac window is key.
  internal struct ControllerWindowFocus: NSViewRepresentable {
    internal final class ObserverView: NSView {
      private weak var game: GameManager?
      private var keyMonitor: Any?
      private var controlHasFocus: Bool = false

      override internal init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        observeFocusChanges()
        observeClosing()
      }

      @available(*, unavailable)
      internal required init?(coder _: NSCoder) {
        fatalError("ControllerWindowFocus creates its view in code.")
      }

      override internal func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        detachGame()
        stopTakingKeys()
        if window != nil, game != nil {
          takeKeys()
          refreshAfterViewUpdate()
        }
      }

      internal func setGame(_ nextGame: GameManager?, controlHasFocus: Bool) {
        self.controlHasFocus = controlHasFocus
        guard game !== nextGame else {
          let controller: GameControllerManager = .shared
          if let game, controller.gameManager === game {
            controller.keyboard.releaseUnavailableKeys()
          }
          return
        }
        detachGame()
        stopTakingKeys()
        game = nextGame
        if window != nil, nextGame != nil {
          takeKeys()
        }
        refreshAfterViewUpdate()
      }

      internal func dismantle() {
        detachGame()
        stopTakingKeys()
        game = nil
      }

      private func observeFocusChanges() {
        let center: NotificationCenter = .default
        let windowChanges: [Notification.Name] = [
          NSWindow.didBecomeKeyNotification,
          NSWindow.didResignKeyNotification,
        ]
        for name in windowChanges {
          center.addObserver(
            self,
            selector: #selector(windowFocusChanged(_:)),
            name: name,
            object: nil
          )
        }
        let applicationChanges: [Notification.Name] = [
          NSApplication.didBecomeActiveNotification,
          NSApplication.didResignActiveNotification,
        ]
        for name in applicationChanges {
          center.addObserver(
            self,
            selector: #selector(applicationFocusChanged(_:)),
            name: name,
            object: NSApplication.shared
          )
        }
      }

      /// Closing the window or quitting pauses, which saves. SwiftUI need not tear the view down.
      private func observeClosing() {
        let center: NotificationCenter = .default
        center.addObserver(
          self,
          selector: #selector(windowClosing(_:)),
          name: NSWindow.willCloseNotification,
          object: nil
        )
        center.addObserver(
          self,
          selector: #selector(applicationTerminating(_:)),
          name: NSApplication.willTerminateNotification,
          object: NSApplication.shared
        )
      }

      /// Keep the Mac quiet only for keys the game is using.
      private func takeKeys() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
          let code: Int = Int(event.keyCode)
          let modifiers: NSEvent.ModifierFlags = event.modifierFlags
          let windowNumber: Int = event.windowNumber
          let isTaken: Bool = MainActor.assumeIsolated {
            self?.takes(code, with: modifiers, in: windowNumber) ?? false
          }
          return isTaken ? nil : event
        }
      }

      private func takes(
        _ code: Int, with modifiers: NSEvent.ModifierFlags, in windowNumber: Int
      ) -> Bool {
        guard let game, windowNumber == window?.windowNumber,
          GameControllerManager.shared.gameManager === game,
          modifiers.isDisjoint(with: [.command, .control, .option]),
          let key = ControllerWindowFocus.gameKey(for: code)
        else {
          return false
        }
        return allows(key) && KeyboardInput.plays(key, in: game)
      }

      /// Both the game and AppKit leave text entry and focused control keys alone.
      private func allows(_ key: GCKeyCode) -> Bool {
        let responder: NSResponder? = window?.firstResponder
        guard !(responder is NSTextView) else {
          return false
        }
        if controlHasFocus || responder is NSControl {
          switch key {
          case .downArrow, .escape, .keypadEnter, .leftArrow, .returnOrEnter, .rightArrow,
            .spacebar, .upArrow:
            return false

          default:
            break
          }
        }
        return true
      }

      private func stopTakingKeys() {
        if let keyMonitor {
          NSEvent.removeMonitor(keyMonitor)
        }
        keyMonitor = nil
      }

      private func refreshAfterViewUpdate() {
        // SwiftUI may update the view during layout. Re-read current focus, not a saved value.
        Task { @MainActor [weak self] in
          self?.refreshFocus()
        }
      }

      @objc
      private func windowFocusChanged(_ event: Notification) {
        guard let eventWindow: NSWindow = event.object as? NSWindow, eventWindow === window else {
          return
        }
        refreshFocus()
      }

      @objc
      private func applicationFocusChanged(_: Notification) {
        refreshFocus()
      }

      @objc
      private func windowClosing(_ event: Notification) {
        guard let eventWindow: NSWindow = event.object as? NSWindow, eventWindow === window else {
          return
        }
        game?.pauseForBackground()
      }

      @objc
      private func applicationTerminating(_: Notification) {
        game?.pauseForBackground()
      }

      private func refreshFocus() {
        guard let game else {
          return
        }
        if window?.isKeyWindow == true, NSApplication.shared.isActive {
          let controller: GameControllerManager = .shared
          controller.attach(game)
          controller.keyboard.allowsKey = { [weak self] key in self?.allows(key) ?? false }
        } else {
          GameControllerManager.shared.detach(game)
        }
      }

      private func detachGame() {
        guard let game else {
          return
        }
        GameControllerManager.shared.detach(game)
      }

      deinit {
        NotificationCenter.default.removeObserver(self)
      }
    }

    private static let gameKeys: [Int: GCKeyCode] = [
      Int(kVK_ANSI_A): .keyA,
      Int(kVK_ANSI_C): .keyC,
      Int(kVK_ANSI_D): .keyD,
      Int(kVK_ANSI_H): .keyH,
      Int(kVK_ANSI_KeypadEnter): .keypadEnter,
      Int(kVK_ANSI_P): .keyP,
      Int(kVK_ANSI_S): .keyS,
      Int(kVK_ANSI_W): .keyW,
      Int(kVK_DownArrow): .downArrow,
      Int(kVK_Escape): .escape,
      Int(kVK_LeftArrow): .leftArrow,
      Int(kVK_Return): .returnOrEnter,
      Int(kVK_RightArrow): .rightArrow,
      Int(kVK_Space): .spacebar,
      Int(kVK_UpArrow): .upArrow,
    ]

    internal let game: GameManager
    internal let controlHasFocus: Bool

    /// Match physical keys as Game Controller does; both forms of Tab stay with AppKit.
    internal static func gameKey(for code: Int) -> GCKeyCode? {
      gameKeys[code]
    }

    internal static func dismantleNSView(_ observer: ObserverView, coordinator _: ()) {
      observer.dismantle()
    }

    internal func makeNSView(context _: Context) -> ObserverView {
      let observer: ObserverView = ObserverView(frame: .zero)
      observer.setGame(game, controlHasFocus: controlHasFocus)
      return observer
    }

    internal func updateNSView(_ observer: ObserverView, context _: Context) {
      observer.setGame(game, controlHasFocus: controlHasFocus)
    }
  }
#endif
