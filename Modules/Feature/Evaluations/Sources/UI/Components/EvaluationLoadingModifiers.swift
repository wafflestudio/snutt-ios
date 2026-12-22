//
//  EvaluationLoadingModifiers.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import SharedUIComponents
import SwiftUI

extension View {
    /// Turns sample content into a loading skeleton: redacted, untouchable, and silent to assistive technologies.
    func skeleton() -> some View {
        redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Loads a screen's content on every appearance until it arrives, so a load cut short by leaving
    /// the screen or switching tabs resumes. A failure is reported through the error alert.
    func loadTask(until isLoaded: Bool, _ load: @escaping () async throws -> Void) -> some View {
        modifier(LoadTaskModifier(isLoaded: isLoaded, load: load))
    }
}

private struct LoadTaskModifier: ViewModifier {
    let isLoaded: Bool
    let load: () async throws -> Void

    @Environment(\.errorAlertHandler) private var errorAlertHandler

    func body(content: Content) -> some View {
        content.task {
            guard !isLoaded else { return }
            await errorAlertHandler.withAlert {
                try await load()
            }
        }
    }
}
