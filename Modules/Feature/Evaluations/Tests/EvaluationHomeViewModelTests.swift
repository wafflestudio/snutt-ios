import Dependencies
import Testing

@testable import Evaluations

@MainActor
struct EvaluationHomeViewModelTests {
    @Test func selectSortReplacesFeed() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()

        try await viewModel.selectSort(.latest)

        #expect(viewModel.homeState.value?.selectedSort == .latest)
        #expect(viewModel.homeState.value?.mainFeed == repository.feeds.value[.latest])
    }

    @Test func selectSortRollsBackOnFailure() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        let previousContent = try #require(viewModel.homeState.value)
        repository.failingSortKinds.setValue([.latest])

        await #expect(throws: StubError.self) {
            try await viewModel.selectSort(.latest)
        }
        #expect(viewModel.homeState.value == previousContent)
    }

    @Test func toggleLikeUpdatesOptimisticallyAndRollsBackOnFailure() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        let evaluation = try #require(viewModel.homeState.value?.mainFeed.first?.evaluation)

        try await viewModel.toggleLike(evaluation)
        #expect(viewModel.homeState.value?.mainFeed.first?.evaluation.like == repository.serverLike(isLiked: true))
        #expect(repository.likeRequests.value == [LikeRequest(id: evaluation.id, isLiked: true)])

        repository.likeError.setValue(StubError())
        let likedEvaluation = try #require(viewModel.homeState.value?.mainFeed.first?.evaluation)
        await #expect(throws: StubError.self) {
            try await viewModel.toggleLike(likedEvaluation)
        }
        #expect(viewModel.homeState.value?.mainFeed.first?.evaluation.like == likedEvaluation.like)
    }

    /// The feed may have been read before the like reached the server.
    @Test func refreshKeepsALikeMadeWhileItWasLoading() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        let like = repository.serverLike(isLiked: true)
        repository.duringNextFetch.setValue {
            try await viewModel.toggleLike(.stub(id: 1))
            repository.feeds.withValue { $0[.recommended]?[0].evaluation.like = like }
        }

        try await viewModel.refresh()

        #expect(viewModel.homeState.value?.mainFeed.first?.evaluation.like == like)
    }

    @Test func failedSortKeepsALikeMadeMeanwhile() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        repository.failingSortKinds.setValue([.latest])
        repository.duringNextFetch.setValue { try await viewModel.toggleLike(.stub(id: 1)) }

        await #expect(throws: StubError.self) {
            try await viewModel.selectSort(.latest)
        }

        #expect(viewModel.homeState.value?.selectedSort == .recommended)
        #expect(viewModel.homeState.value?.mainFeed.first?.evaluation.like == repository.serverLike(isLiked: true))
    }

    /// Going back to the first sort fails while the second is still loading, so the feed never left the first.
    @Test func failedSortSelectsTheSortTheFeedIsIn() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        repository.failingSortKinds.setValue([.recommended])
        repository.duringNextFetch.setValue { try? await viewModel.selectSort(.recommended) }

        try await viewModel.selectSort(.latest)

        #expect(viewModel.homeState.value?.selectedSort == .recommended)
        #expect(viewModel.homeState.value?.feedSort == .recommended)
        #expect(viewModel.homeState.value?.mainFeed == repository.feeds.value[.recommended])
    }

    @Test func createdEvaluationOpensHighlightedLectureDetail() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()

        try await viewModel.didCreateEvaluation(99, for: 7)

        #expect(viewModel.path == [.lectureDetail(7, highlighting: 99, referrer: .write)])
    }

    @Test func refreshKeepsSelectedSort() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        try await viewModel.selectSort(.latest)

        repository.feeds.withValue { $0[.latest] = [.stub(id: 9)] }

        try await viewModel.refresh()

        #expect(viewModel.homeState.value?.selectedSort == .latest)
        #expect(viewModel.homeState.value?.mainFeed.map(\.id) == [9])
    }

    @Test func refreshLoadsTheHomeWhenNothingIsShownYet() async throws {
        let repository = StubEvaluationRepository()
        repository.failingSortKinds.setValue([.recommended])
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try? await viewModel.load()
        #expect(viewModel.homeState.isFailed)
        repository.failingSortKinds.setValue([])

        try await viewModel.refresh()

        #expect(viewModel.homeState.value?.selectedSort == .recommended)
    }

    @Test func failedFirstLoadOffersRetryThatRecovers() async throws {
        let repository = StubEvaluationRepository()
        repository.failingSortKinds.setValue([.recommended])
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }

        await #expect(throws: StubError.self) {
            try await viewModel.load()
        }
        #expect(viewModel.homeState == .failed)

        repository.failingSortKinds.setValue([])
        try await viewModel.load()
        #expect(viewModel.homeState.value != nil)
    }

    @Test func failedReloadKeepsShownContent() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        let content = try #require(viewModel.homeState.value)
        repository.failingSortKinds.setValue([.recommended])

        await #expect(throws: StubError.self) {
            try await viewModel.load()
        }
        #expect(viewModel.homeState.value == content)
    }
}
