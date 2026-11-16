//
//  EvaluationEmailVerificationViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AnalyticsInterface
import AuthInterface
import Dependencies
import Foundation
import Observation

/// The evaluation server rejects users without a verified SNU email, so they verify one before seeing evaluations.
@MainActor
@Observable
final class EvaluationEmailVerificationViewModel {
    typealias Status = EvaluationEmailVerificationStatusStore.Status

    static let emailDomain = "@snu.ac.kr"
    static let codeLength = 6
    /// How long the server accepts a code after sending it.
    static let codeLifetime: TimeInterval = 180

    var emailID = ""
    var code = ""
    /// The address the latest code was sent to, or `nil` before one is requested.
    private(set) var codeRecipient: String?
    private(set) var codeExpiration: Date?
    private(set) var isRequestingCode = false
    private(set) var isVerifying = false
    /// Set when the email is already verified by another account, which the user can only resolve elsewhere.
    private(set) var isEmailInUse = false

    @ObservationIgnored
    @Dependency(\.authRepository) private var authRepository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    @Dependency(\.date) private var date

    @ObservationIgnored
    @Dependency(\.evaluationEmailVerificationStatusStore) private var statusStore

    var status: Status {
        statusStore.status
    }

    var canRequestCode: Bool {
        !emailID.trimmingCharacters(in: .whitespaces).isEmpty && !isRequestingCode
    }

    func canVerify(at now: Date) -> Bool {
        code.count == Self.codeLength && !isCodeExpired(at: now) && !isVerifying
    }

    func isCodeExpired(at now: Date) -> Bool {
        codeExpiration.map { now >= $0 } ?? false
    }

    func remainingCodeTime(at now: Date) -> TimeInterval {
        codeExpiration.map { max(0, $0.timeIntervalSince(now)) } ?? 0
    }

    func checkStatus() async {
        await statusStore.check()
    }

    func requestCode() async throws {
        // Views call this from a new task, so a second tap can arrive before the first call marks itself in flight.
        guard canRequestCode else { return }
        let email = emailID.trimmingCharacters(in: .whitespaces) + Self.emailDomain
        isRequestingCode = true
        defer { isRequestingCode = false }
        isEmailInUse = false
        do {
            try await authRepository.sendVerificationCode(email: email)
        } catch {
            if case .predefined(.duplicateEmail) = error.apiClientError {
                isEmailInUse = true
            }
            throw error
        }
        code = ""
        codeRecipient = email
        codeExpiration = date.now.addingTimeInterval(Self.codeLifetime)
    }

    func verify() async throws {
        guard !isVerifying else { return }
        isVerifying = true
        defer { isVerifying = false }
        try await authRepository.confirmEmailVerification(code: code)
        analyticsLogger.logEvent(AnalyticsAction.verifyEmail)
        statusStore.markVerified()
    }
}
