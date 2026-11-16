//
//  EvaluationTopBar.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import SwiftUI

extension View {
    /// Places bar content above a scrolling view: as a bar with the system scroll edge effect on iOS 26,
    /// and as an opaque inset before that.
    @ViewBuilder
    func topBar(@ViewBuilder _ content: () -> some View) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .top, content: content)
        } else {
            safeAreaInset(edge: .top, spacing: 0) {
                content()
                    .background(Color(uiColor: .systemBackground))
            }
        }
    }
}
