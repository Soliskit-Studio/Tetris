//
//  ControllerWindowFocus.swift
//  Tetris
//
//  Created by David Solis on 12/20/26.
//

#if os(macOS)
  import AppKit
  import SwiftUI

  /// Routes controller and keyboard input to this game only while its Mac window is key.
  internal struct ControllerWindowFocus: NSViewRepresentable {
    internal final class ObserverView: NSView {
      private weak var game: GameManager?
      private var keyMonitor: Any?

      override internal init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        observeFocusChanges()
      }

      @available(*, unavailable)
      internal required init?(coder _: NSCoder) {
        fatalError("ControllerWindowFocus creates its view in code.")
      }

      override internal func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        detachGame()
        stopTakingKeys()
        if window != nil {
          takeKeys()
          refreshAfterViewUpdate()
        }
      }

      internal func setGame(_ nextGame: GameManager?) {
        guard game !== nextGame else {
          return
        }
        detachGame()
        game = nextGame
        refreshAfterViewUpdate()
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

      /// The Mac beeps at a key that nothing in the window takes. The game reads the keyboard
      /// itself, so its window takes the keys, except shortcuts and Tab.
      private func takeKeys() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
          let key: String? = event.charactersIgnoringModifiers
          let modifiers: NSEvent.ModifierFlags = event.modifierFlags
          let windowNumber: Int = event.windowNumber
          let isTaken: Bool = MainActor.assumeIsolated {
            self?.takes(key, with: modifiers, in: windowNumber) ?? false
          }
          return isTaken ? nil : event
        }
      }

      /// Outside play, Space still presses the selected button.
      private func takes(
        _ key: String?, with modifiers: NSEvent.ModifierFlags, in windowNumber: Int
      ) -> Bool {
        windowNumber == window?.windowNumber
          && modifiers.isDisjoint(with: [.command, .control, .option])
          && key != "\t" && (key != " " || game?.state == .playing)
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

      private func refreshFocus() {
        guard let game else {
          return
        }
        if window?.isKeyWindow == true, NSApplication.shared.isActive {
          GameControllerManager.shared.attach(game)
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

    internal let game: GameManager

    internal static func dismantleNSView(_ observer: ObserverView, coordinator _: ()) {
      observer.setGame(nil)
    }

    internal func makeNSView(context _: Context) -> ObserverView {
      let observer: ObserverView = ObserverView(frame: .zero)
      observer.setGame(game)
      return observer
    }

    internal func updateNSView(_ observer: ObserverView, context _: Context) {
      observer.setGame(game)
    }
  }
#endif
