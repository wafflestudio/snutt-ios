import Dependencies
import Testing
import TimetableInterface

@testable import Evaluations

@MainActor
struct EvaluationWriteViewModelTests {
    @Test func loadSelectsMostRecentWritableSemester() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationWriteViewModel(lectureID: 1)
        }

        try await viewModel.load()

        #expect(viewModel.draft.semesterLectureID == 2)
        #expect(!viewModel.canSubmit)
    }

    @Test func editingKeepsOriginalSemesterAndSubmitsOnlyChanges() async throws {
        let repository = StubEvaluationRepository()
        let evaluation = LectureEvaluation(
            id: 42,
            lectureID: 1,
            rating: 4,
            scores: EvaluationScores(gradeSatisfaction: 3, teachingSkill: 4, gains: 5, lifeBalance: 2),
            content: String(repeating: "가", count: EvaluationValidation.minimumContentLength),
            quarter: Quarter(year: 2026, semester: .first),
            like: EvaluationLike(count: 3, isLiked: false),
            permissions: .modify
        )
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationWriteViewModel(lectureID: 1, editing: evaluation)
        }

        try await viewModel.load()

        #expect(viewModel.draft.semesterLectureID == 3)
        #expect(!viewModel.hasUnsavedChanges)
        #expect(!viewModel.canSubmit)

        viewModel.rating = 5
        let savedID = try await viewModel.submit()

        #expect(savedID == 42)
        #expect(repository.updateRequests.value == [UpdateRequest(id: 42, semesterLectureID: nil)])
    }

    /// The server drops a lecture from a semester when it is cancelled or its instructor changes.
    @Test func editingWorksWhenTheServerNoLongerOffersTheSemester() async throws {
        let repository = StubEvaluationRepository()
        let quarter = Quarter(year: 2019, semester: .first)
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationWriteViewModel(lectureID: 1, editing: .stub(id: 42, quarter: quarter))
        }
        try await viewModel.load()
        let target = try #require(viewModel.targetState.value)
        #expect(viewModel.unofferedQuarter(in: target) == quarter)
        #expect(!viewModel.hasUnsavedChanges)

        viewModel.scores = Dictionary(uniqueKeysWithValues: EvaluationCriterion.allCases.map { ($0, 3) })
        viewModel.content = String(repeating: "가", count: EvaluationValidation.minimumContentLength)
        _ = try await viewModel.submit()
        viewModel.semesterLectureID = 1
        _ = try await viewModel.submit()

        #expect(repository.updateRequests.value.map(\.semesterLectureID) == [nil, 1])
    }

    @Test func newEvaluationNeedsASemester() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationWriteViewModel(lectureID: 1)
        }
        try await viewModel.load()
        viewModel.rating = 4
        viewModel.scores = Dictionary(uniqueKeysWithValues: EvaluationCriterion.allCases.map { ($0, 3) })
        viewModel.content = String(repeating: "가", count: EvaluationValidation.minimumContentLength)
        #expect(viewModel.canSubmit)

        viewModel.semesterLectureID = nil
        #expect(!viewModel.canSubmit)
    }

    @Test func loadSelectsTheSemesterTheLectureWasTakenIn() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationWriteViewModel(lectureID: 1, takenQuarter: Quarter(year: 2025, semester: .first))
        }

        try await viewModel.load()

        #expect(viewModel.semesterLectureID == 1)
        #expect(!viewModel.hasUnsavedChanges)
    }

    @Test func loadFallsBackWhenTheTakenSemesterIsAlreadyEvaluated() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationWriteViewModel(lectureID: 1, takenQuarter: Quarter(year: 2026, semester: .first))
        }

        try await viewModel.load()

        #expect(viewModel.semesterLectureID == 2)
    }
}
