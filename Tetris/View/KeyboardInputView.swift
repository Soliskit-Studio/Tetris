//
//  KeyboardInputView.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import SwiftUI

#if canImport(UIKit)
  internal struct KeyboardInputView: UIViewControllerRepresentable {
    internal var moveLeft: () -> Void
    internal var moveRight: () -> Void
    internal var rotate: () -> Void
    internal var drop: () -> Void
    internal var hold: () -> Void

    internal func makeUIViewController(context _: Context) -> KeyboardInputViewController {
      let viewController: KeyboardInputViewController = KeyboardInputViewController()
      viewController.moveLeftAction = moveLeft
      viewController.moveRightAction = moveRight
      viewController.rotateAction = rotate
      viewController.dropAction = drop
      viewController.holdAction = hold
      return viewController
    }

    internal func updateUIViewController(
      _: KeyboardInputViewController, context _: Context
    ) {
      // Nothing to update; the controller is configured once when created.
    }
  }
#endif
