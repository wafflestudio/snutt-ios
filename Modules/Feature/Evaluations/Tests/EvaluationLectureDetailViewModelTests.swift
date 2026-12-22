import Dependencies
import Testing

@testable import Evaluations

@MainActor
struct EvaluationLectureDetailViewModelTests {
    @Test func clearingAnOlderHighlightKeepsTheNewerOne() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1, highlightedEvaluationID: 1)
        }
        try await viewModel.didSaveEvaluation(99)

        viewModel.clearHighlight(1)
        #expect(viewModel.highlightedEvaluationID == 99)

        viewModel.clearHighlight(99)
        #expect(viewModel.highlightedEvaluationID == nil)
    }

    @Test func loadIncludesTheUsersOwnEvaluationsInRecommendedOrder() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1)
        }

        try await viewModel.load()

        #expect(viewModel.contentState.value?.selectedSort == .recommended)
        #expect(viewModel.contentState.value?.evaluations.items == repository.lectureEvaluations[.recommended])
    }

    @Test func selectSortReplacesEvaluationsAndKeepsSortOnReload() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1)
        }
        try await viewModel.load()

        try await viewModel.selectSort(.latest)
        #expect(viewModel.contentState.value?.evaluations.items == repository.lectureEvaluations[.latest])

        try await viewModel.load()
        #expect(viewModel.contentState.value?.selectedSort == .latest)
        #expect(viewModel.contentState.value?.evaluations.items == repository.lectureEvaluations[.latest])
    }

    @Test func selectSortRollsBackOnFailure() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1)
        }
        try await viewModel.load()
        let previousContent = try #require(viewModel.contentState.value)
        repository.failingSortKinds.setValue([.latest])

        await #expect(throws: StubError.self) {
            try await viewModel.selectSort(.latest)
        }
        #expect(viewModel.contentState.value == previousContent)
    }

    @Test func reloadKeepsASortPickedMeanwhile() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1)
        }
        try await viewModel.load()
        repository.duringNextFetch.setValue { try await viewModel.selectSort(.latest) }

        try await viewModel.load()

        #expect(viewModel.contentState.value?.selectedSort == .latest)
        #expect(viewModel.contentState.value?.evaluationsSort == .latest)
        #expect(viewModel.contentState.value?.evaluations.items == repository.lectureEvaluations[.latest])
    }

    @Test func deletedEvaluationIsGoneEvenIfTheReloadFails() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1)
        }
        try await viewModel.load()
        repository.failingSortKinds.setValue([.recommended])

        await #expect(throws: StubError.self) {
            try await viewModel.deleteEvaluation(10)
        }

        #expect(viewModel.contentState.value?.evaluations.items.map(\.id) == [11])
    }

    @Test func toggleLikeAppliesTheServerLikeState() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1)
        }
        try await viewModel.load()
        let evaluation = try #require(viewModel.contentState.value?.evaluations.items.first)

        try await viewModel.toggleLike(evaluation)

        #expect(viewModel.contentState.value?.evaluations.items.first?.like == repository.serverLike(isLiked: true))
    }

    @Test func createdEvaluationIsHighlightedOnceReloaded() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationLectureDetailViewModel(lectureID: 1)
        }

        try await viewModel.didSaveEvaluation(99)

        #expect(viewModel.contentState.value != nil)
        #expect(viewModel.highlightedEvaluationID == 99)
    }
}
