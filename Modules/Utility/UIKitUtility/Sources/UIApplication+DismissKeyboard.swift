//
//  UIApplication+DismissKeyboard.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import UIKit

extension UIApplication {
    @MainActor public static func dismissKeyboard() {
        _ = shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
