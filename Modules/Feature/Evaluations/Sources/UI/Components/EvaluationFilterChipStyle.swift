//
//  EvaluationFilterChipStyle.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import SharedUIComponents
import SwiftUI

extension View {
    /// A capsule chip: Liquid Glass (optionally tinted) on iOS 26, a flat fill with a hairline before that.
    @ViewBuilder
    func filterChipStyle(tint: Color? = nil, fallbackFill: Color) -> some View {
        let chip = fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        if #available(iOS 26, *) {
            chip
                .glassEffect(
                    tint.map { Glass.regular.tint($0.opacity(0.18)) }?.interactive() ?? .regular.interactive(),
                    in: .capsule
                )
        } else {
            chip
                .background(fallbackFill, in: .capsule)
                .overlay {
                    if let tint {
                        Capsule()
                            .strokeBorder(tint.opacity(0.5))
                    }
                }
        }
    }

    /// Interactive glass already reacts to touches, so chips only scale themselves before iOS 26.
    @ViewBuilder
    func filterChipButtonStyle() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.plain)
        } else {
            buttonStyle(.animatable(scale: 0.94))
        }
    }

    @ViewBuilder
    func glassEffectContainerIfAvailable(spacing: CGFloat) -> some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) {
                self
            }
        } else {
            self
        }
    }
}
