import APIClientInterface
import Combine
import Dependencies
import Foundation
import Testing
import TimetableInterface

@testable import Evaluations

/// Screens keep their own copies of the evaluations they loaded, so a change made on one has to reach the rest.
@MainActor
struct EvaluationChangeTests {
    private let repository = StubEvaluationRepository(myEvaluationFeed: [.stub(id: 1), .stub(id: 5)])
    private let notificationCenter = NotificationCenter()
    /// The like state every stubbed evaluation starts with.
    private let untouched = EvaluationLike(count: 0, isLiked: false)

    private func make<ViewModel>(_ viewModel: () -> ViewModel) -> ViewModel {
        withDependencies {
            $0.evaluationRepository = repository
            $0.notificationCenter = notificationCenter
        } operation: {
            viewModel()
        }
    }

    /// The feed, which shows evaluations 1 and 2, and the user's own list, which shows 1 and 5, both loaded.
    private func makeLoadedLists() async throws -> (feed: EvaluationSeeAllViewModel, mine: MyEvaluationsViewModel) {
        let feed = make { EvaluationSeeAllViewModel(initialSort: .recommended) }
        let mine = make { MyEvaluationsViewModel() }
        try await feed.load()
        try await mine.load()
        return (feed, mine)
    }

    /// Waits for the other screens to apply what was posted, which reaches them asynchronously.
    private func waitUntil(_ isApplied: () -> Bool) async throws {
        for _ in 0..<100 where !isApplied() {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(isApplied())
    }

    private func likes(_ items: [EvaluationWithLecture]?) -> [EvaluationLike]? {
        items?.map(\.evaluation.like)
    }

    @Test func likeOnOneScreenShowsOnTheOthers() async throws {
        let (feed, mine) = try await makeLoadedLists()
        let detail = make { EvaluationLectureDetailViewModel(lectureID: 1) }
        let like = repository.serverLike(isLiked: true)

        try await detail.toggleLike(.stub(id: 1))

        try await waitUntil { likes(mine.evaluationsState.value?.items) == [like, untouched] }
        #expect(likes(feed.feedState.value?.items) == [like, untouched])
    }

    @Test func failedLikeStaysOnTheScreenThatTriedIt() async throws {
        let (_, mine) = try await makeLoadedLists()
        let postedCount = LockIsolated(0)
        let subscription = notificationCenter.publisher(for: EvaluationChangedMessage.name)
            .sink { _ in postedCount.withValue { $0 += 1 } }
        repository.likeError.setValue(StubError())

        await #expect(throws: StubError.self) {
            try await mine.toggleLike(.stub(id: 1))
        }

        #expect(likes(mine.evaluationsState.value?.items) == [untouched, untouched])
        #expect(postedCount.value == 0)
        subscription.cancel()
    }

    /// The screen that made a change already shows it, so a message arriving later can't undo something newer.
    @Test func screenSkipsItsOwnMessages() async throws {
        let (feed, mine) = try await makeLoadedLists()
        let staleLike = EvaluationLike(count: 9, isLiked: true)

        notificationCenter.post(.liked(1, staleLike), from: mine)

        try await waitUntil { likes(feed.feedState.value?.items) == [staleLike, untouched] }
        #expect(likes(mine.evaluationsState.value?.items) == [untouched, untouched])
    }

    @Test func editShowsOnOtherScreensAsTheServerSavedIt() async throws {
        let (feed, mine) = try await makeLoadedLists()
        let write = make { EvaluationWriteViewModel(lectureID: 1, editing: .stub(id: 1)) }
        try await write.load()
        let content = String(repeating: "나", count: EvaluationValidation.minimumContentLength)
        write.rating = 2
        write.scores = Dictionary(uniqueKeysWithValues: EvaluationCriterion.allCases.map { ($0, 3) })
        write.content = content

        _ = try await write.submit()

        try await waitUntil {
            feed.feedState.value?.items.first?.evaluation.content == content
                && mine.evaluationsState.value?.items.first?.evaluation.content == content
        }
        for edited in [feed.feedState.value?.items.first, mine.evaluationsState.value?.items.first] {
            #expect(edited?.id == 1)
            #expect(edited?.evaluation.rating == 2)
            #expect(edited?.evaluation.like.count == StubEvaluationRepository.likeCountAfterEdit)
            #expect(edited?.lecture.title == "강의 1")
        }
        // The edit moved the evaluation to another semester, and the other one stays where it was.
        #expect(mine.sections?.map { $0.items.map(\.id) } == [[1], [5]])
        #expect(!mine.isMissingNewEvaluation)
    }

    @Test func deletionRemovesTheEvaluationFromOtherScreens() async throws {
        let (feed, mine) = try await makeLoadedLists()
        let detail = make { EvaluationLectureDetailViewModel(lectureID: 1) }

        try await detail.deleteEvaluation(1)

        try await waitUntil { mine.evaluationsState.value?.items.map(\.id) == [5] }
        #expect(feed.feedState.value?.items.map(\.id) == [2])
    }

    @Test func myEvaluationsReloadAfterTheUserWritesANewOne() async throws {
        let (_, mine) = try await makeLoadedLists()
        let write = make { EvaluationWriteViewModel(lectureID: 1) }
        try await write.load()
        write.rating = 4
        write.scores = Dictionary(uniqueKeysWithValues: EvaluationCriterion.allCases.map { ($0, 4) })
        write.content = String(repeating: "가", count: EvaluationValidation.minimumContentLength)

        _ = try await write.submit()
        try await waitUntil { mine.isMissingNewEvaluation }

        try await mine.load()
        #expect(!mine.isMissingNewEvaluation)
    }

    /// Someone else's edit reset the likes or the user liked it on another device, so the screen was out of date.
    @Test(arguments: [ProblemType.duplicateEvaluationLike, .evaluationNotLiked])
    func likeTheServerAlreadyHasIsCorrectedOnEveryScreen(problem: ProblemType) async throws {
        let (feed, mine) = try await makeLoadedLists()
        let problemError = try serverProblem(problem)
        repository.likeError.setValue(problemError)

        try await mine.toggleLike(.stub(id: 1))

        let like = StubEvaluationRepository.refetchedLike
        #expect(likes(mine.evaluationsState.value?.items) == [like, untouched])
        try await waitUntil { likes(feed.feedState.value?.items) == [like, untouched] }
    }

    @Test func homeReloadsTakenLecturesAfterAnotherScreenWritesOrDeletes() async throws {
        let quarter = Quarter(year: 2025, semester: .second)
        repository.takenLectures.setValue([.stub(id: 1, quarter: quarter)])
        let home = make { EvaluationHomeViewModel() }
        try await home.load()
        func hasMyEvaluation() -> Bool? {
            home.homeState.value?.takenLectureGroups.first?.lectures.first?.hasMyEvaluation
        }
        #expect(hasMyEvaluation() == false)
        let otherScreen = NSObject()

        repository.takenLectures.setValue([.stub(id: 1, quarter: quarter, hasMyEvaluation: true)])
        notificationCenter.post(.created(99, lectureID: 1), from: otherScreen)
        try await waitUntil { hasMyEvaluation() == true }

        repository.takenLectures.setValue([.stub(id: 1, quarter: quarter)])
        notificationCenter.post(.deleted(99), from: otherScreen)
        try await waitUntil { hasMyEvaluation() == false }
        #expect(!home.areTakenLecturesOutdated)
    }

    @Test func detailIsOutdatedOnlyByEvaluationsOfItsLecture() async throws {
        let detail = make { EvaluationLectureDetailViewModel(lectureID: 1) }
        try await detail.load()
        let otherScreen = NSObject()

        notificationCenter.post(.created(98, lectureID: 2), from: otherScreen)
        notificationCenter.post(.liked(10, EvaluationLike(count: 5, isLiked: true)), from: otherScreen)
        try await waitUntil { detail.contentState.value?.evaluations.items.first?.like.count == 5 }
        #expect(!detail.isOutdated)

        notificationCenter.post(.created(99, lectureID: 1), from: otherScreen)
        try await waitUntil { detail.isOutdated }
        try await detail.load()
        #expect(!detail.isOutdated)
    }

    @Test func homeAppliesChangesToTheFeedAndTheTakenLectures() async throws {
        let quarter = Quarter(year: 2025, semester: .second)
        let repository = StubEvaluationRepository(
            takenLectures: [.stub(id: 1, quarter: quarter, recentEvaluations: [.stub(id: 1), .stub(id: 9)])]
        )
        let home = withDependencies {
            $0.evaluationRepository = repository
            $0.notificationCenter = notificationCenter
        } operation: {
            EvaluationHomeViewModel()
        }
        try await home.load()
        let otherScreen = NSObject()
        let like = EvaluationLike(count: 3, isLiked: true)

        // What the home gets when it reloads the taken lectures after the deletion.
        var likedEvaluation = LectureEvaluation.stub(id: 9)
        likedEvaluation.like = like
        let takenLecture = TakenLecture.stub(id: 1, quarter: quarter, recentEvaluations: [likedEvaluation])
        repository.takenLectures.setValue([takenLecture])

        // Posted back to back, so the home also has to keep the second while it applies the first.
        notificationCenter.post(.liked(9, like), from: otherScreen)
        notificationCenter.post(.deleted(1), from: otherScreen)

        try await waitUntil { home.homeState.value?.mainFeed.map(\.id) == [2] }
        let recentEvaluations = home.homeState.value?.takenLectureGroups.flatMap(\.lectures)
            .flatMap(\.recentEvaluations)
        #expect(recentEvaluations?.map(\.id) == [9])
        #expect(recentEvaluations?.first?.like == like)
    }
}
