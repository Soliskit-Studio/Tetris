//
//  ControllerWindowFocus.swift
//  Tetris
//
//  Created by David Solis on 12/20/26.
//

#if os(macOS)
  import AppKit
  import SwiftUI

  /// Routes controller input to this game only while its Mac window is key.
  internal struct ControllerWindowFocus: NSViewRepresentable {
    internal final class ObserverView: NSView {
      private weak var game: GameManager?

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
        if window != nil {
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
