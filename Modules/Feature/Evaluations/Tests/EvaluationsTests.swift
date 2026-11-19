import AuthInterface
import Combine
import Dependencies
import DependenciesAdditions
import Foundation
import Testing
import TimetableInterface

@testable import Evaluations

// MARK: - Domain

@Suite struct EvaluationDomainTests {
    @Test func draftRequiresEveryFieldBeforeSubmission() {
        var draft = EvaluationDraft()
        #expect(draft.submission == nil)

        draft.semesterLectureID = 10
        draft.rating = 4
        draft.scores = [.gradeSatisfaction: 3, .teachingSkill: 4, .gains: 5]
        draft.content = String(repeating: "가", count: EvaluationDraft.minimumContentLength)
        #expect(draft.submission == nil)

        draft.scores[.lifeBalance] = 2
        let submission = try? #require(draft.submission)
        #expect(submission?.semesterLectureID == 10)
        #expect(submission?.scores.lifeBalance == 2)
    }

    @Test func draftCountsContentWithoutSurroundingWhitespace() {
        var draft = EvaluationDraft()
        draft.content = "   " + String(repeating: "a", count: EvaluationDraft.minimumContentLength - 1) + "\n\n"
        #expect(!draft.meetsMinimumContentLength)
        draft.content += "b"
        #expect(draft.meetsMinimumContentLength)
    }

    @Test func draftRejectsRatingsTheServerWouldRefuse() {
        var draft = EvaluationDraft()
        draft.semesterLectureID = 10
        draft.rating = 0.5
        draft.scores = [.gradeSatisfaction: 3, .teachingSkill: 4, .gains: 5, .lifeBalance: 1]
        draft.content = String(repeating: "가", count: EvaluationDraft.minimumContentLength)
        #expect(draft.submission == nil)

        draft.rating = 1
        #expect(draft.submission != nil)

        draft.scores[.gains] = 0.5
        #expect(draft.submission == nil)

        draft.scores[.gains] = 3.5
        #expect(draft.submission == nil)
    }

    @Test func editingAsksAgainForHalfStarRatings() {
        let evaluation = LectureEvaluation(
            id: 1,
            lectureID: 1,
            rating: 4.5,
            scores: EvaluationScores(gradeSatisfaction: 3, teachingSkill: 4.5, gains: 5, lifeBalance: 2),
            content: "내용",
            quarter: Quarter(year: 2025, semester: .first),
            like: EvaluationLike(count: 0, isLiked: false),
            permissions: .modify
        )

        let draft = EvaluationDraft(editing: evaluation)

        #expect(draft.rating == nil)
        #expect(draft.scores == [.gradeSatisfaction: 3, .gains: 5, .lifeBalance: 2])
    }

    @Test func submissionNeedsTheMinimumLengthAndTrimsContent() {
        var draft = EvaluationDraft()
        draft.semesterLectureID = 10
        draft.rating = 4
        draft.scores = [.gradeSatisfaction: 3, .teachingSkill: 4, .gains: 5, .lifeBalance: 1]
        let content = String(repeating: "가", count: EvaluationDraft.minimumContentLength)
        draft.content = String(content.dropLast()) + "   "
        #expect(draft.submission == nil)

        draft.content = "  " + content + "\n"
        #expect(draft.submission?.content == content)
    }

    @Test func englishCountsUseSingularAndPluralForms() throws {
        let path = try #require(EvaluationsResources.bundle.path(forResource: "en", ofType: "lproj"))
        let english = try #require(Bundle(path: path))
        // The plural form follows the locale the string is formatted in, which is English when the app is.
        func text(_ key: String, _ count: Int) -> String {
            String(
                format: english.localizedString(forKey: key, value: nil, table: nil),
                locale: Locale(identifier: "en"),
                count
            )
        }

        #expect(text("lecture.credit", 1) == "1 credit")
        #expect(text("lecture.credit", 3) == "3 credits")
        #expect(text("rating.evaluationCount.accessibility", 1) == "1 review")
        #expect(text("filter.active.accessibility", 2) == "2 filters applied")
        #expect(text("edit.likeResetNotice", 1) == "Editing this review resets its 1 like.")
    }

    @Test func likeToggleAdjustsCount() {
        let like = EvaluationLike(count: 3, isLiked: false)
        #expect(like.toggled() == EvaluationLike(count: 4, isLiked: true))
        #expect(like.toggled().toggled() == like)
        #expect(EvaluationLike(count: 0, isLiked: true).toggled().count == 0)
    }

    @Test func pagedContentAppendsWithoutDuplicates() {
        let first = LectureEvaluation.stub(id: 1)
        let second = LectureEvaluation.stub(id: 2)
        let content = PagedContent(CursorPage(items: [first], nextCursor: "a"))
            .appending(CursorPage(items: [first, second], nextCursor: nil))

        #expect(content.items.map(\.id) == [1, 2])
        #expect(content.nextCursor == nil)
    }

    @Test func searchQueryNeedsTextOrTags() {
        #expect(!LectureSearchQuery(text: "  ", tags: []).isSearchable)
        #expect(LectureSearchQuery(text: "인공지능", tags: []).isSearchable)
        #expect(LectureSearchQuery(text: "", tags: [SearchTag(id: 6, name: "1학년")]).isSearchable)
    }
}

// MARK: - Use Case

@Suite struct EvaluationHomeUseCaseTests {
    @Test func loadHomeUsesRecommendedFeedAndGroupsTakenLectures() async throws {
        let repository = StubEvaluationRepository(
            takenLectures: [
                .stub(id: 1, quarter: Quarter(year: 2025, semester: .first), averageRating: 4.5),
                .stub(
                    id: 2,
                    quarter: Quarter(year: 2025, semester: .second),
                    recentEvaluations: [.stub(id: 20, lectureID: 2)]
                ),
                .stub(id: 3, quarter: Quarter(year: 2025, semester: .first)),
            ]
        )

        let home = try await EvaluationHomeUseCase(repository: repository).loadHome()

        #expect(home.selectedSort.kind == .recommended)
        #expect(home.availableSorts.map(\.kind) == [.recommended, .latest])
        #expect(home.mainFeed == repository.feeds.value[.recommended])
        #expect(
            home.takenLectureGroups.map(\.quarter) == [
                Quarter(year: 2025, semester: .second), Quarter(year: 2025, semester: .first),
            ]
        )
        #expect(home.takenLectureGroups[1].lectures.map(\.id) == [1, 3])
        #expect(home.takenLectureGroups[1].lectures[0].averageRating == 4.5)
        #expect(home.takenLectureGroups[0].lectures[0].recentEvaluations.map(\.id) == [20])
    }

    @Test func loadHomeFailsWithoutRequiredSorts() async {
        let repository = StubEvaluationRepository(sorts: [EvaluationSort(id: 1, kind: .latest)])

        await #expect(throws: EvaluationError.missingRequiredSort) {
            try await EvaluationHomeUseCase(repository: repository).loadHome()
        }
    }
}

// MARK: - View Models

@MainActor
@Suite struct EvaluationHomeViewModelTests {
    @Test func selectSortReplacesFeed() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = withTestDependencies {
            $0.evaluationRepository = repository
        } operation: {
            EvaluationHomeViewModel()
        }
        try await viewModel.load()
        let latestSort = try #require(viewModel.homeState.value?.availableSorts.last)

        try await viewModel.selectSort(latestSort)

        #expect(viewModel.homeState.value?.selectedSort == latestSort)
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
            try await viewModel.selectSort(previousContent.availableSorts[1])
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

        repository.failsLike.setValue(true)
        let likedEvaluation = try #require(viewModel.homeState.value?.mainFeed.first?.evaluation)
        await #expect(throws: StubError.self) {
            try await viewModel.toggleLike(likedEvaluation)
        }
        #expect(viewModel.homeState.value?.mainFeed.first?.evaluation.like == likedEvaluation.like)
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
        let latestSort = try #require(viewModel.homeState.value?.availableSorts.last)
        try await viewModel.selectSort(latestSort)

        repository.feeds.withValue { $0[.latest] = [.stub(id: 9)] }

        try await viewModel.refresh()

        #expect(viewModel.homeState.value?.selectedSort == latestSort)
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

        #expect(viewModel.homeState.value?.selectedSort.kind == .recommended)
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

@MainActor
@Suite struct EvaluationLectureDetailViewModelTests {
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

        #expect(viewModel.contentState.value?.sort == .recommended)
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
        #expect(viewModel.contentState.value?.sort == .latest)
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

@MainActor
@Suite struct EvaluationSearchViewModelTests {
    @Test func searchLoadsResultsAndResetsWhenQueryIsCleared() async throws {
        let viewModel = makeViewModel(store: StubFilterStore())
        viewModel.queryText = "인공지능"

        try await viewModel.search()
        guard case .loaded(let results) = viewModel.resultState else {
            Issue.record("Expected loaded results")
            return
        }
        #expect(results.query.text == "인공지능")
        #expect(results.nextPage == 1)

        viewModel.queryText = ""
        #expect(viewModel.resultState == .idle)
    }

    @Test func applyingFiltersPersistsAndSearches() async throws {
        let store = StubFilterStore()
        let viewModel = makeViewModel(store: store)
        let tag = SearchTag(id: 25, name: "3학점")

        try await viewModel.applyFilterTags([tag])

        #expect(viewModel.isPresented)
        #expect(store.tags.value == [tag])
        guard case .loaded(let results) = viewModel.resultState else {
            Issue.record("Expected loaded results")
            return
        }
        #expect(results.query.tags == [tag])
    }

    @Test func restoresPersistedFilters() {
        let tag = SearchTag(id: 6, name: "1학년")
        let viewModel = makeViewModel(store: StubFilterStore(tags: [tag]))
        #expect(viewModel.filterTags == [tag])
    }

    private func makeViewModel(store: StubFilterStore) -> EvaluationSearchViewModel {
        withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
            $0.evaluationSearchFilterStore = store
        } operation: {
            EvaluationSearchViewModel()
        }
    }
}

@MainActor
@Suite struct EvaluationWriteViewModelTests {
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
            content: String(repeating: "가", count: EvaluationDraft.minimumContentLength),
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
        #expect(repository.updateRequests.value == [42])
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

@MainActor
@Suite struct EvaluationPageLoaderTests {
    private var content: PagedContent<LectureEvaluation> {
        PagedContent(items: (1...8).map { .stub(id: $0) }, nextCursor: "next")
    }

    @Test func loadsTheNextPageOnceARowNearTheEndAppears() async {
        let loader = EvaluationPageLoader()
        let requestedCursors = LockIsolated<[String]>([])
        let fetch: (String) async throws -> CursorPage<LectureEvaluation> = { cursor in
            requestedCursors.withValue { $0.append(cursor) }
            return CursorPage(items: [.stub(id: 9)], nextCursor: nil)
        }

        #expect(await loader.nextPage(after: 3, of: content, fetch: fetch) == nil)
        let loaded = await loader.nextPage(after: 4, of: content, fetch: fetch)

        #expect(loaded?.cursor == "next")
        #expect(loaded?.page.items.map(\.id) == [9])
        #expect(requestedCursors.value == ["next"])
    }

    @Test func asksForNothingPastTheLastPage() async {
        let loader = EvaluationPageLoader()
        let lastPage = PagedContent<LectureEvaluation>(items: [.stub(id: 1)], nextCursor: nil)

        let loaded = await loader.nextPage(after: 1, of: lastPage) { _ in
            Issue.record("The last page has no next page to fetch")
            return CursorPage(items: [], nextCursor: nil)
        }

        #expect(loaded == nil)
    }

    @Test func failedPageCanBeRequestedAgain() async {
        let loader = EvaluationPageLoader()

        let failed = await loader.nextPage(after: 8, of: content) { _ in throw StubError() }
        let retried = await loader.nextPage(after: 8, of: content) { _ in
            CursorPage(items: [.stub(id: 9)], nextCursor: nil)
        }

        #expect(failed == nil)
        #expect(retried?.page.items.map(\.id) == [9])
    }
}

@MainActor
@Suite struct MyEvaluationsViewModelTests {
    /// The server orders evaluations by when they were written, so a semester's evaluations can be apart.
    @Test func groupsEvaluationsBySemesterWhateverOrderTheyArriveIn() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository(
                myEvaluationFeed: [
                    .stub(id: 3, quarter: Quarter(year: 2025, semester: .first)),
                    .stub(id: 2, quarter: Quarter(year: 2025, semester: .second)),
                    .stub(id: 1, quarter: Quarter(year: 2025, semester: .first)),
                ]
            )
        } operation: {
            MyEvaluationsViewModel()
        }

        try await viewModel.load()

        let sections = try #require(viewModel.sections)
        #expect(sections.map { $0.items.map(\.id) } == [[2], [3, 1]])
        #expect(
            sections.map(\.quarter) == [
                Quarter(year: 2025, semester: .second), Quarter(year: 2025, semester: .first),
            ]
        )
    }
}

/// Screens keep their own copies of the evaluations they loaded, so a change made on one has to reach the rest.
@MainActor
@Suite struct EvaluationChangeTests {
    private let recommended = EvaluationSort(id: 2, kind: .recommended)
    private let repository = StubEvaluationRepository(myEvaluationFeed: [.stub(id: 1), .stub(id: 5)])
    private let notificationCenter = NotificationCenter.Dependency(NotificationCenter())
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
        let feed = make { EvaluationSeeAllViewModel(initialSort: recommended, availableSorts: [recommended]) }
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
        repository.failsLike.setValue(true)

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
        let content = String(repeating: "나", count: EvaluationDraft.minimumContentLength)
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
        write.content = String(repeating: "가", count: EvaluationDraft.minimumContentLength)

        _ = try await write.submit()
        try await waitUntil { mine.isMissingNewEvaluation }

        try await mine.load()
        #expect(!mine.isMissingNewEvaluation)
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

@MainActor
@Suite struct EvaluationEmailVerificationViewModelTests {
    /// A view model per entry point, all reading one status store as they do in the app.
    private func makeViewModels(
        count: Int = 1,
        authRepository: AuthRepositorySpy,
        accessToken: LockIsolated<String?> = LockIsolated("token"),
        now: Date = Date(timeIntervalSince1970: 0)
    ) -> [EvaluationEmailVerificationViewModel] {
        let authState = AuthStateSpy()
        authState.getClosure = { _ in accessToken.value }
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
        #expect(viewModel.codeRecipient == "snutt@snu.ac.kr")

        viewModel.code = "123456"
        #expect(viewModel.canVerify(at: now.addingTimeInterval(179)))
        #expect(!viewModel.canVerify(at: now.addingTimeInterval(180)))

        try await viewModel.verify()
        #expect(authRepository.confirmEmailVerificationCodeReceivedCode == "123456")
        #expect(viewModel.status == .verified)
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

    @Test func statusDoesNotCarryOverToAnotherSession() async {
        let authRepository = AuthRepositorySpy()
        authRepository.fetchIsEmailVerifiedReturnValue = true
        let accessToken = LockIsolated<String?>("first")
        let viewModel = makeViewModels(authRepository: authRepository, accessToken: accessToken)[0]
        await viewModel.checkStatus()
        #expect(viewModel.status == .verified)

        accessToken.setValue("second")

        #expect(viewModel.status == .checking)
    }
}

// MARK: - API Mapping

@Suite struct EvaluationAPIMappingTests {
    @Test func decodesSnakeCaseEvaluationFeed() throws {
        let json = """
            {
              "content": [{
                "id": 33931, "user_id": "185189", "content": "좋은 수업",
                "grade_satisfaction": 3.0, "teaching_skill": 4.0, "gains": 5.0, "life_balance": 2.5,
                "rating": 4.0, "like_count": 2, "is_hidden": false, "is_reported": false, "is_liked": true,
                "from_snuev": false, "year": 2026, "semester": 1,
                "lecture": {"id": 49268, "title": "창의적통합설계2 ", "instructor": "Chenglin Fan"},
                "is_modifiable": false, "is_reportable": true, "is_mine": false
              }],
              "cursor": "next", "last": false, "size": 20
            }
            """
        let response = try JSONDecoder().decode(
            Components.Schemas.LegacyEvCursorPageLegacyEvaluationWithLectureDto.self,
            from: Data(json.utf8)
        )

        let page = response.evaluationPage()
        let item = try #require(page.items.first)

        #expect(page.nextCursor == "next")
        #expect(item.lecture.title == "창의적통합설계2")
        #expect(item.evaluation.quarter == Quarter(year: 2026, semester: .first))
        #expect(item.evaluation.scores?.lifeBalance == 2.5)
        #expect(item.evaluation.like == EvaluationLike(count: 2, isLiked: true))
        #expect(item.evaluation.permissions == .report)
    }

    @Test func malformedItemsAreSkippedInsteadOfFailingThePage() throws {
        let json = """
            {
              "content": [{
                "id": 1, "content": "학기 값이 잘못됨", "rating": 4.0, "like_count": 0, "is_liked": false, "user_id": "1",
                "is_hidden": false, "is_reported": false, "from_snuev": false,
                "year": 2026, "semester": 9,
                "lecture": {"id": 10, "title": "강의", "instructor": ""},
                "is_modifiable": false, "is_reportable": true, "is_mine": false
              }, {
                "id": 2, "content": "정상", "rating": 4.0, "like_count": 0, "is_liked": false, "user_id": "1",
                "is_hidden": false, "is_reported": false, "from_snuev": false,
                "year": 2026, "semester": 1,
                "lecture": {"id": 11, "title": "강의", "instructor": ""},
                "is_modifiable": false, "is_reportable": true, "is_mine": false
              }],
              "last": true, "size": 20
            }
            """
        let response = try JSONDecoder().decode(
            Components.Schemas.LegacyEvCursorPageLegacyEvaluationWithLectureDto.self,
            from: Data(json.utf8)
        )

        #expect(response.evaluationPage().items.map(\.id) == [2])
    }

    @Test func lastPageHasNoNextCursor() throws {
        let json = #"{"content": [], "cursor": "ignored", "last": true, "size": 20}"#
        let response = try JSONDecoder().decode(
            Components.Schemas.LegacyEvCursorPageLegacyEvaluationWithLectureDto.self,
            from: Data(json.utf8)
        )
        #expect(response.evaluationPage().nextCursor == nil)
    }

    @Test func legacyEvaluationsWithoutScoresMapToNilScores() throws {
        let json = """
            {
              "id": 1, "user_id": "u", "content": "c", "rating": 3.5, "like_count": 0,
              "is_hidden": false, "is_reported": false, "is_liked": false, "from_snuev": true,
              "year": 2019, "semester": 3, "lecture_id": 7, "is_modifiable": true, "is_reportable": false, "is_mine": true
            }
            """
        let evaluation = try JSONDecoder().decode(
            Components.Schemas.LegacyEvaluationWithSemesterDto.self,
            from: Data(json.utf8)
        ).lectureEvaluation()

        #expect(evaluation.scores == nil)
        #expect(evaluation.quarter == Quarter(year: 2019, semester: .second))
        #expect(evaluation.permissions == .modify)
    }

    @Test func decodesLectureSummaryWithEvaluationCount() throws {
        let json = """
            {
              "id": 49268, "title": "창의적통합설계2", "instructor": "Chenglin Fan", "department": "컴퓨터공학부",
              "course_number": "M1522.000300", "credit": 3, "academic_year": "4학년", "classification": "전선",
              "evaluation": {
                "avg_grade_satisfaction": 3.0, "avg_teaching_skill": 3.5, "avg_gains": 4.0,
                "avg_life_balance": 2.0, "avg_rating": 4.0, "evaluation_count": 12
              }
            }
            """
        let summary = try JSONDecoder().decode(
            Components.Schemas.LegacyEvLectureSummaryResponse.self,
            from: Data(json.utf8)
        ).lectureEvaluationSummary(lectureID: 49268)

        #expect(summary.evaluationCount == 12)
        #expect(summary.averageRating == 4.0)
        #expect(summary.averageScores?.teachingSkill == 3.5)
        #expect(summary.info.metadataText == "컴퓨터공학부 · 전선 · \(EvaluationsStrings.lectureCredit(3))")
    }

    @Test func takenLectureCarriesRatingRecentEvaluationsAndMyEvaluationState() throws {
        let json = """
            {
              "content": [{
                "id": 49268, "title": "편집디자인", "instructor": "김민지", "department": "디자인과",
                "course_number": "M1", "credit": 3, "academic_year": "3학년", "classification": "전선",
                "taken_year": 2025, "taken_semester": 3,
                "avg_rating": 4.6, "evaluation_count": 12, "my_evaluation_exists": true,
                "recent_evaluations": [{
                  "id": 1, "user_id": "u", "content": "  좋은 수업  ", "rating": 4.0, "like_count": 12,
                  "is_hidden": false, "is_reported": false, "is_liked": false, "from_snuev": false,
                  "year": 2025, "semester": 3, "lecture_id": 49268,
                  "is_modifiable": true, "is_reportable": false, "is_mine": true
                }]
              }],
              "total_count": 1
            }
            """
        let response = try JSONDecoder().decode(
            Components.Schemas.LegacyTakenLecturesResponse.self,
            from: Data(json.utf8)
        )
        let lecture = try #require(response.content.first).takenLecture()

        #expect(lecture.takenQuarter == Quarter(year: 2025, semester: .second))
        #expect(lecture.averageRating == 4.6)
        #expect(lecture.hasMyEvaluation)
        #expect(lecture.recentEvaluations.map(\.content) == ["좋은 수업"])
        #expect(lecture.recentEvaluations.first?.like == EvaluationLike(count: 12, isLiked: false))
    }

    @Test func mainTagsMapToSupportedSortsInServerOrder() {
        let group = Components.Schemas.LegacyEvTagGroupDto(
            id: 1,
            name: "main",
            ordering: -1,
            tags: [
                .init(id: 2, key: "RECOMMENDED", name: "Recommended", ordering: 3),
                .init(id: 1, key: "RECENT", name: "Recent", ordering: 1),
                .init(id: 3, key: "WELL_TAUGHT", name: "명강", ordering: 4),
            ]
        )
        #expect(
            group.evaluationSorts == [
                EvaluationSort(id: 1, kind: .latest), EvaluationSort(id: 2, kind: .recommended),
            ]
        )
    }
}

// MARK: - Test Doubles

/// `withDependencies` with a notification center of the test's own. Every list view model subscribes to one
/// as it is created, and the default test value fails any test that touches it.
private func withTestDependencies<Result>(
    _ updateValues: (inout DependencyValues) throws -> Void,
    operation: () throws -> Result
) rethrows -> Result {
    try withDependencies {
        $0.notificationCenter = NotificationCenter.Dependency(NotificationCenter())
        try updateValues(&$0)
    } operation: {
        try operation()
    }
}

private struct StubError: Error {}

private struct LikeRequest: Equatable {
    let id: EvaluationID
    let isLiked: Bool
}

private final class StubEvaluationRepository: EvaluationRepository {
    let sorts: [EvaluationSort]
    let feeds: LockIsolated<[EvaluationSort.Kind: [EvaluationWithLecture]]>
    let takenLectures: [TakenLecture]
    let averageRatings: [EvaluationLectureID: Double]
    let lectureEvaluations: [EvaluationSort.Kind: [LectureEvaluation]]
    let myEvaluationFeed: [EvaluationWithLecture]

    let failingSortKinds = LockIsolated<Set<EvaluationSort.Kind>>([])
    let failsLike = LockIsolated(false)
    let likeRequests = LockIsolated<[LikeRequest]>([])
    let updateRequests = LockIsolated<[EvaluationID]>([])

    init(
        sorts: [EvaluationSort] = [EvaluationSort(id: 2, kind: .recommended), EvaluationSort(id: 1, kind: .latest)],
        takenLectures: [TakenLecture] = [],
        averageRatings: [EvaluationLectureID: Double] = [:],
        myEvaluationFeed: [EvaluationWithLecture] = []
    ) {
        self.sorts = sorts
        self.feeds = LockIsolated([
            .recommended: [.stub(id: 1), .stub(id: 2)],
            .latest: [.stub(id: 3)],
        ])
        self.takenLectures = takenLectures
        self.averageRatings = averageRatings
        self.lectureEvaluations = [
            .recommended: [.stub(id: 10), .stub(id: 11)],
            .latest: [.stub(id: 11), .stub(id: 10)],
        ]
        self.myEvaluationFeed = myEvaluationFeed
    }

    func fetchMainSorts() async throws -> [EvaluationSort] { sorts }

    func fetchEvaluations(sort: EvaluationSort, cursor: String?) async throws -> CursorPage<EvaluationWithLecture> {
        if failingSortKinds.value.contains(sort.kind) { throw StubError() }
        return CursorPage(items: feeds.value[sort.kind] ?? [], nextCursor: nil)
    }

    func fetchTakenLectures() async throws -> [TakenLecture] { takenLectures }

    func fetchLectureSummary(lectureID: EvaluationLectureID) async throws -> LectureEvaluationSummary {
        LectureEvaluationSummary(
            info: .stub(id: lectureID),
            averageRating: averageRatings[lectureID],
            averageScores: nil,
            evaluationCount: 0
        )
    }

    func fetchLectureEvaluations(
        lectureID: EvaluationLectureID,
        sort: EvaluationSort.Kind,
        cursor: String?
    ) async throws -> CursorPage<LectureEvaluation> {
        if failingSortKinds.value.contains(sort) { throw StubError() }
        return CursorPage(items: lectureEvaluations[sort] ?? [], nextCursor: nil)
    }

    func fetchMyEvaluations(cursor: String?) async throws -> CursorPage<EvaluationWithLecture> {
        CursorPage(items: myEvaluationFeed, nextCursor: nil)
    }

    func fetchSearchTagGroups() async throws -> [SearchTagGroup] { [] }

    func searchLectures(query: LectureSearchQuery, page: Int) async throws -> LectureSearchPage {
        LectureSearchPage(results: [], page: page, isLast: false)
    }

    func fetchWriteTarget(lectureID: EvaluationLectureID) async throws -> EvaluationWriteTarget {
        EvaluationWriteTarget(
            lecture: EvaluationLectureBrief(id: lectureID, title: "강의", instructor: nil),
            semesterLectures: [
                SemesterLecture(id: 3, quarter: Quarter(year: 2026, semester: .first), hasMyEvaluation: true),
                SemesterLecture(id: 2, quarter: Quarter(year: 2025, semester: .second), hasMyEvaluation: false),
                SemesterLecture(id: 1, quarter: Quarter(year: 2025, semester: .first), hasMyEvaluation: false),
            ]
        )
    }

    func createEvaluation(_ submission: EvaluationSubmission) async throws -> EvaluationID { 1 }

    /// The like count an edit leaves, which no evaluation in the stub's lists starts with.
    static let likeCountAfterEdit = 7

    func updateEvaluation(id: EvaluationID, _ submission: EvaluationSubmission) async throws -> LectureEvaluation {
        updateRequests.withValue { $0.append(id) }
        return LectureEvaluation(
            id: id,
            lectureID: 1,
            rating: submission.rating,
            scores: submission.scores,
            content: submission.content,
            quarter: Quarter(year: 2026, semester: .first),
            like: EvaluationLike(count: Self.likeCountAfterEdit, isLiked: false),
            permissions: .modify
        )
    }

    func deleteEvaluation(id: EvaluationID) async throws {}

    /// A count no client-side toggle produces, so tests can tell the server's value was applied.
    func serverLike(isLiked: Bool) -> EvaluationLike {
        EvaluationLike(count: 42, isLiked: isLiked)
    }

    func setLiked(_ isLiked: Bool, evaluationID: EvaluationID) async throws -> EvaluationLike {
        if failsLike.value { throw StubError() }
        likeRequests.withValue { $0.append(LikeRequest(id: evaluationID, isLiked: isLiked)) }
        return serverLike(isLiked: isLiked)
    }

    func reportEvaluation(id: EvaluationID, reason: String) async throws {}
}

private struct StubFilterStore: EvaluationSearchFilterStore {
    let tags: LockIsolated<[SearchTag]>

    init(tags: [SearchTag] = []) {
        self.tags = LockIsolated(tags)
    }

    func loadTags() -> [SearchTag] { tags.value }
    func saveTags(_ tags: [SearchTag]) { self.tags.setValue(tags) }
}

extension LectureEvaluation {
    fileprivate static func stub(
        id: EvaluationID,
        lectureID: EvaluationLectureID = 1,
        quarter: Quarter = Quarter(year: 2025, semester: .second)
    ) -> LectureEvaluation {
        LectureEvaluation(
            id: id,
            lectureID: lectureID,
            rating: 4,
            scores: nil,
            content: "내용",
            quarter: quarter,
            like: EvaluationLike(count: 0, isLiked: false),
            permissions: .report
        )
    }
}

extension EvaluationWithLecture {
    fileprivate static func stub(
        id: EvaluationID,
        quarter: Quarter = Quarter(year: 2025, semester: .second)
    ) -> EvaluationWithLecture {
        EvaluationWithLecture(
            evaluation: .stub(id: id, lectureID: EvaluationLectureID(id.rawValue), quarter: quarter),
            lecture: EvaluationLectureBrief(id: EvaluationLectureID(id.rawValue), title: "강의 \(id)", instructor: nil)
        )
    }
}

extension EvaluationLectureInfo {
    fileprivate static func stub(id: EvaluationLectureID) -> EvaluationLectureInfo {
        EvaluationLectureInfo(
            brief: EvaluationLectureBrief(id: id, title: "강의 \(id)", instructor: nil),
            department: nil,
            academicYear: nil,
            classification: nil,
            credit: nil
        )
    }
}

extension TakenLecture {
    fileprivate static func stub(
        id: EvaluationLectureID,
        quarter: Quarter,
        averageRating: Double? = nil,
        recentEvaluations: [LectureEvaluation] = []
    ) -> TakenLecture {
        TakenLecture(
            info: .stub(id: id),
            takenQuarter: quarter,
            averageRating: averageRating,
            recentEvaluations: recentEvaluations,
            hasMyEvaluation: false
        )
    }
}
