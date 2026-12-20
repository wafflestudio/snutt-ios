//
//  ResetPasswordScene.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AuthInterface
import SharedUIComponents
import SwiftUI

struct ResetPasswordScene: View {
    let viewModel: OnboardViewModel

    @State private var localID = ""
    @State private var isLoading = false

    @FocusState private var isFocused: Bool
    @Environment(\.errorAlertHandler) private var errorAlertHandler

    private var isButtonEnabled: Bool {
        !localID.isEmpty && !isLoading
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 40) {
                Text(AuthStrings.resetPasswordIdTitle)
                    .font(.system(size: 17, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)

                AnimatableTextField(
                    label: AuthStrings.resetPasswordIdLabel,
                    placeholder: AuthStrings.resetPasswordIdPlaceholder,
                    text: $localID
                )
                .focused($isFocused)
                .onSubmit {
                    submit()
                }
            }

            Spacer().frame(height: 48)

            ProminentButton(label: AuthStrings.resetPasswordCodeButton, isEnabled: isButtonEnabled) {
                submit()
            }

            Spacer()
        }
        .navigationTitle(AuthStrings.resetPasswordTitle)
        .navigationBarTitleDisplayMode(.inline)
        .padding(.top, 44)
        .padding(.horizontal, 20)
        .onAppear {
            isFocused = true
        }
    }

    /// The server sends the code to the account's email right away, and returns that email masked.
    private func submit() {
        guard isButtonEnabled else { return }
        errorAlertHandler.withAlert {
            isLoading = true
            defer { isLoading = false }

            let localID = Username(rawValue: localID)
            let maskedEmail = try await viewModel.requestPasswordReset(localID: localID)
            isFocused = false
            viewModel.paths.append(.verificationCode(email: maskedEmail, mode: .resetPassword, localID: localID))
        }
    }
}

#Preview {
    NavigationStack {
        ResetPasswordScene(viewModel: .init())
    }
}
