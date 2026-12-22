import APIClientInterface
import AuthInterface
import Dependencies
import Foundation
import Testing

@testable import Evaluations

@MainActor
struct EvaluationEmailVerificationViewModelTests {
    /// A view model per entry point, all reading one status store as they do in the app.
    private func makeViewModels(
        count: Int = 1,
        authRepository: AuthRepositorySpy,
        session: LockIsolated<[AuthStateType: String]> = LockIsolated([.userID: "1", .accessToken: "token"]),
        now: Date = Date(timeIntervalSince1970: 0)
    ) -> [EvaluationEmailVerificationViewModel] {
        let authState = AuthStateSpy()
        authState.getClosure = { session.value[$0] }
        return withTestDependencies {
            $0.authRepository = authRepository
            $0.authState = authState
            $0.date.now = now
        } operation: {
            let statusStore = EvaluationEmailVerificationStatusStore()
            return withTestDependencies {
                $0.evaluationEmailVerificationStatusStore = statusStore
            } operation: {
                (0..<count).map { _ in EvaluationEmailVerificationViewModel() }
            }
        }
    }

    @Test func verifiesWithCodeSentToSNUEmail() async throws {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedReturnValue = false
        let now = Date(timeIntervalSince1970: 0)
        let viewModel = makeViewModels(authRepository: authRepository, now: now)[0]

        await viewModel.checkStatus()
        #expect(viewModel.status == .unverified)

        viewModel.emailID = " snutt "
        try await viewModel.requestCode()
        #expect(authRepository.sendVerificationCodeEmailReceivedEmail == "snutt@snu.ac.kr")
        #expect(viewModel.sentCode?.recipient == "snutt@snu.ac.kr")

        viewModel.code = "123456"
        #expect(viewModel.canVerify(at: now.addingTimeInterval(179)))
        #expect(!viewModel.canVerify(at: now.addingTimeInterval(180)))

        try await viewModel.verify()
        #expect(authRepository.confirmEmailVerificationCodeReceivedCode == "123456")
        #expect(viewModel.status == .verified)
    }

    @Test func anotherCodeCanBeRequestedOnceTheServerAllowsIt() async throws {
        let now = Date(timeIntervalSince1970: 0)
        let viewModel = makeViewModels(authRepository: AuthRepositorySpy(), now: now)[0]
        viewModel.emailID = "snutt"
        #expect(viewModel.canRequestCode(at: now))

        try await viewModel.requestCode()

        #expect(!viewModel.canRequestCode(at: now.addingTimeInterval(59)))
        #expect(viewModel.canRequestCode(at: now.addingTimeInterval(60)))
    }

    @Test func noCodeCanBeRequestedWhileVerifying() async throws {
        let authRepository = AuthRepositorySpy()
        let viewModel = makeViewModels(authRepository: authRepository)[0]
        viewModel.emailID = "snutt"
        viewModel.code = "123456"
        authRepository.confirmEmailVerificationCodeClosure = { _ in
            try await viewModel.requestCode()
        }

        try await viewModel.verify()

        #expect(authRepository.confirmEmailVerificationCodeCallsCount == 1)
        #expect(authRepository.sendVerificationCodeEmailCallsCount == 0)
        #expect(viewModel.canRequestCode(at: Date(timeIntervalSince1970: 0)))
    }

    @Test func alreadyVerifiedUserIsLetIn() async throws {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedReturnValue = false
        let viewModel = makeViewModels(authRepository: authRepository)[0]
        await viewModel.checkStatus()
        authRepository.sendVerificationCodeEmailThrowableError = try serverProblem(.emailAlreadyVerified)

        viewModel.emailID = "snutt"
        try await viewModel.requestCode()

        #expect(viewModel.status == .verified)
        #expect(viewModel.sentCode == nil)
    }

    @Test func unverifiedUserIsCheckedAgain() async throws {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedReturnValue = false
        let viewModel = makeViewModels(authRepository: authRepository)[0]
        await viewModel.checkStatus()

        authRepository.fetchIsEmailVerifiedThrowableError = StubError()
        await viewModel.checkStatus()
        #expect(viewModel.status == .unverified)

        authRepository.fetchIsEmailVerifiedThrowableError = nil
        authRepository.fetchIsEmailVerifiedReturnValue = true
        await viewModel.checkStatus()
        #expect(viewModel.status == .verified)
    }

    @Test func emailTakenWhileVerifyingShowsTheGuide() async throws {
        let authRepository = AuthRepositorySpy()
        authRepository.confirmEmailVerificationCodeThrowableError = try serverProblem(.duplicateEmail)
        let viewModel = makeViewModels(authRepository: authRepository)[0]
        viewModel.code = "123456"

        await #expect(throws: ServerProblem.self) {
            try await viewModel.verify()
        }

        #expect(viewModel.isEmailInUse)
    }

    @Test func statusOfAUserWhoSignedOutMeanwhileIsDropped() async {
        let authRepository = AuthRepositorySpy()
        let session = LockIsolated<[AuthStateType: String]>([.userID: "1"])
        authRepository.fetchIsEmailVerifiedClosure = {
            session.setValue([.userID: "2"])
            return true
        }
        let viewModel = makeViewModels(authRepository: authRepository, session: session)[0]

        await viewModel.checkStatus()

        #expect(viewModel.status == .checking)
    }

    @Test func verifyingAtOneEntryPointOpensTheOthers() async throws {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedReturnValue = false
        let viewModels = makeViewModels(count: 2, authRepository: authRepository)
        await viewModels[0].checkStatus()
        #expect(viewModels[1].status == .unverified)

        viewModels[1].code = "123456"
        try await viewModels[1].verify()

        #expect(viewModels[0].status == .verified)
    }

    @Test func failedCheckLetsNobodyInAndCanBeRetried() async {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedThrowableError = StubError()
        let viewModel = makeViewModels(authRepository: authRepository)[0]

        await viewModel.checkStatus()
        #expect(viewModel.status == .failed)

        authRepository.fetchIsEmailVerifiedThrowableError = nil
        authRepository.fetchIsEmailVerifiedReturnValue = false
        await viewModel.checkStatus()
        #expect(viewModel.status == .unverified)
    }

    @Test func statusDoesNotCarryOverToAnotherUser() async {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedReturnValue = true
        let session = LockIsolated<[AuthStateType: String]>([.userID: "1"])
        let viewModel = makeViewModels(authRepository: authRepository, session: session)[0]
        await viewModel.checkStatus()
        #expect(viewModel.status == .verified)

        session.setValue([.userID: "2"])

        #expect(viewModel.status == .checking)
    }

    /// The app replaces the access token whenever it expires, which must not send the user back to the check.
    @Test func statusOutlivesTheAccessToken() async {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedReturnValue = true
        let session = LockIsolated<[AuthStateType: String]>([.userID: "1", .accessToken: "expired"])
        let viewModel = makeViewModels(authRepository: authRepository, session: session)[0]
        await viewModel.checkStatus()

        session.setValue([.userID: "1", .accessToken: "refreshed"])

        #expect(viewModel.status == .verified)
    }
}
