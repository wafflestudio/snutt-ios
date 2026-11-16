//
//  EvaluationLoadFailedView.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import SharedUIComponents
import SwiftUI

/// Stands in for a screen's content when its first load failed, offering a retry.
struct EvaluationLoadFailedView: View {
    /// Loads the content again. A failure is reported through the error alert.
    let retry: () async throws -> Void

    @Environment(\.errorAlertHandler) private var errorAlertHandler

    var body: some View {
        ContentUnavailableView {
            Label(EvaluationsStrings.errorLoadFailed, systemImage: "exclamationmark.triangle")
        } description: {
            Text(EvaluationsStrings.errorRetrySuggestion)
        } actions: {
            Button(SharedUIComponentsStrings.errorViewButtonLabel) {
                errorAlertHandler.withAlert {
                    try await retry()
                }
            }
            .buttonStyle(.bordered)
            .tint(EvaluationDesignColor.accent)
        }
    }
}

#Preview {
    EvaluationLoadFailedView(retry: {})
}
