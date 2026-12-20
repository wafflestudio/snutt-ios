//
//  EnterNewPasswordScene.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AuthInterface
import SharedUIComponents
import SwiftUI

struct EnterNewPasswordScene: View {
    let viewModel: OnboardViewModel
    let resetToken: String

    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var showAlert = false
    @State private var alertType: AlertType = .success
    @State private var isLoading = false

    @FocusState private var focusedField: Field?
    @Environment(\.errorAlertHandler) private var errorAlertHandler

    private enum Field: Hashable {
        case password
        case confirmPassword
    }

    private enum AlertType {
        case success
        case backConfirm
        case passwordMismatch
        case passwordInvalid
        var title: String {
            switch self {
            case .success:
                return AuthStrings.findidButton
            case .backConfirm, .passwordMismatch, .passwordInvalid:
                return ""
            }
        }

        var message: String {
            switch self {
            case .success:
                return AuthStrings.newPasswordSuccess
            case .backConfirm:
                return AuthStrings.newPasswordBackConfirm
            case .passwordMismatch:
                return AuthStrings.newPasswordNotEqual
            case .passwordInvalid:
                return AuthStrings.newPasswordNotValid
            }
        }
    }

    var isButtonEnabled: Bool {
        !password.isEmpty && password == confirmPassword && !isLoading
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 48) {
            VStack(alignment: .leading, spacing: 40) {
                Text(AuthStrings.newPasswordDescription)
                    .font(.system(size: 17, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 24) {
                    AnimatableTextField(
                        label: "",
                        placeholder: AuthStrings.newPasswordPlaceholder,
                        secure: true,
                        text: $password
                    )
                    .focused($focusedField, equals: .password)
                    .onSubmit {
                        focusedField = .confirmPassword
                    }

                    AnimatableTextField(
                        label: "",
                        placeholder: AuthStrings.newPasswordConfirmPlaceholder,
                        secure: true,
                        submitLabel: .done,
                        text: $confirmPassword
                    )
                    .focused($focusedField, equals: .confirmPassword)
                    .onSubmit {
                        submit()
                    }
                }
            }

            ProminentButton(label: AuthStrings.newPasswordButton, isEnabled: isButtonEnabled) {
                submit()
            }

            Spacer()
        }
        .onAppear {
            focusedField = .password
        }
        .navigationTitle(AuthStrings.newPasswordTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    alertType = .backConfirm
                    showAlert = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                        Text(AuthStrings.resetPasswordIdLabel)
                    }
                    .padding(.leading, -8)
                }
            }
        }
        .padding(.top, 44)
        .padding(.horizontal, 20)
        .alert(alertType.title, isPresented: $showAlert) {
            if alertType == .backConfirm {
                Button(AuthStrings.findidButton) {
                    returnToIDEntry()
                }
                Button(AuthStrings.alertCancel, role: .cancel) {}
            } else {
                Button(AuthStrings.findidButton) {
                    if alertType == .success {
                        // Pop to root
                        viewModel.paths.removeAll()
                    }
                }
            }
        } message: {
            Text(alertType.message)
        }
    }

    /// Skips the code entry, because the server discards a code once it is verified.
    private func returnToIDEntry() {
        guard let index = viewModel.paths.lastIndex(of: .resetLocalPassword) else { return }
        viewModel.paths.removeSubrange((index + 1)...)
    }

    private func submit() {
        guard password == confirmPassword else {
            alertType = .passwordMismatch
            showAlert = true
            return
        }

        guard Validation.check(password: password) else {
            alertType = .passwordInvalid
            showAlert = true
            return
        }

        errorAlertHandler.withAlert {
            isLoading = true
            defer { isLoading = false }

            try await viewModel.resetPassword(resetToken: resetToken, password: password)

            focusedField = nil
            alertType = .success
            showAlert = true
        }
    }
}

#Preview {
    NavigationStack {
        EnterNewPasswordScene(viewModel: .init(), resetToken: "token")
    }
}
