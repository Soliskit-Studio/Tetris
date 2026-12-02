//
//  KeyboardInputViewController.swift
//  Tetris
//
//  Created by David Solis on 3/15/24.
//

import UIKit

internal class KeyboardInputViewController: UIViewController {
  internal var moveLeftAction: (() -> Void)?
  internal var moveRightAction: (() -> Void)?
  internal var rotateAction: (() -> Void)?
  internal var dropAction: (() -> Void)?
  internal var holdAction: (() -> Void)?

  override internal var canBecomeFirstResponder: Bool { true }

  override internal var keyCommands: [UIKeyCommand]? {
    return [
      UIKeyCommand(
        action: #selector(moveLeft), input: "a", modifierFlags: [],
        discoverabilityTitle: "Move Piece Left"),
      UIKeyCommand(
        action: #selector(moveRight), input: "d", modifierFlags: [],
        discoverabilityTitle: "Move Piece Right"),
      UIKeyCommand(
        action: #selector(rotate), input: "w", modifierFlags: [], discoverabilityTitle: "Rotate"),
      UIKeyCommand(
        action: #selector(drop), input: "s", modifierFlags: [], discoverabilityTitle: "Drop Piece"),
      UIKeyCommand(
        action: #selector(hold), input: "h", modifierFlags: [],
        discoverabilityTitle: "Hold or Switch Piece"),
    ]
  }

  @objc internal func moveLeft() {
    moveLeftAction?()
  }

  @objc internal func moveRight() {
    moveRightAction?()
  }

  @objc internal func rotate() {
    rotateAction?()
  }

  @objc internal func drop() {
    dropAction?()
  }

  @objc internal func hold() {
    holdAction?()
  }
}
