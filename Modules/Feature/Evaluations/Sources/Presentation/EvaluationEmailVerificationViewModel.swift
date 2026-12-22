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
    /// How long the server refuses to send another code after sending one.
    static let resendInterval: TimeInterval = 60

    /// A verification code the server sent, and until when it accepts it.
    struct SentCode: Equatable {
        let recipient: String
        let expiration: Date
        /// When another code can be requested.
        let resendDate: Date
    }

    /// The request in flight. One at a time, because a new code replaces the one being verified.
    enum Activity {
        case idle
        case requestingCode
        case verifying
    }

    var emailID = ""
    var code = ""
    /// The latest code sent, or `nil` before one is requested.
    private(set) var sentCode: SentCode?
    private(set) var activity = Activity.idle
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

    func canRequestCode(at now: Date) -> Bool {
        !emailID.trimmingCharacters(in: .whitespaces).isEmpty && activity == .idle && remainingResendTime(at: now) == 0
    }

    /// How long the user has to wait before requesting another code.
    func remainingResendTime(at now: Date) -> TimeInterval {
        sentCode.map { max(0, $0.resendDate.timeIntervalSince(now)) } ?? 0
    }

    func canVerify(at now: Date) -> Bool {
        code.count == Self.codeLength && !isCodeExpired(at: now) && activity == .idle
    }

    func isCodeExpired(at now: Date) -> Bool {
        sentCode.map { now >= $0.expiration } ?? false
    }

    func remainingCodeTime(at now: Date) -> TimeInterval {
        sentCode.map { max(0, $0.expiration.timeIntervalSince(now)) } ?? 0
    }

    func checkStatus() async {
        await statusStore.check()
    }

    func requestCode() async throws {
        // Views call this from a new task, so a second tap can arrive before the first call marks itself in flight.
        guard canRequestCode(at: date.now) else { return }
        let email = emailID.trimmingCharacters(in: .whitespaces) + Self.emailDomain
        activity = .requestingCode
        defer { activity = .idle }
        isEmailInUse = false
        // The server starts counting the code's lifetime before it sends the email, so the app counts from the request.
        // The resend interval counts from the response, so the button never comes back before the server is ready.
        let requestDate = date.now
        do {
            try await authRepository.sendVerificationCode(email: email)
        } catch  where error.serverProblem?.type == .emailAlreadyVerified {
            // Verified on another device, or by an earlier attempt whose response never arrived.
            statusStore.markVerified()
            return
        } catch {
            noteEmailInUse(error)
            throw error
        }
        code = ""
        sentCode = SentCode(
            recipient: email,
            expiration: requestDate.addingTimeInterval(Self.codeLifetime),
            resendDate: date.now.addingTimeInterval(Self.resendInterval)
        )
    }

    func verify() async throws {
        guard activity == .idle else { return }
        activity = .verifying
        defer { activity = .idle }
        isEmailInUse = false
        do {
            try await authRepository.confirmEmailVerification(code: code)
        } catch {
            noteEmailInUse(error)
            throw error
        }
        analyticsLogger.logEvent(AnalyticsAction.verifyEmail)
        statusStore.markVerified()
    }

    private func noteEmailInUse(_ error: any Error) {
        if error.serverProblem?.type == .duplicateEmail {
            isEmailInUse = true
        }
    }
}
