import Dependencies
import Testing
import TimetableInterface

@testable import Evaluations

@MainActor
struct EvaluationSearchViewModelTests {
    @Test func searchLoadsResultsAndResetsWhenQueryIsCleared() async throws {
        let viewModel = makeViewModel(store: StubFilterStore())
        viewModel.queryText = "인공지능"

        try await viewModel.search()
        guard case .loaded(let results) = viewModel.resultState else {
            Issue.record("Expected loaded results")
            return
        }
        #expect(results.query.text == "인공지능")
        #expect(results.lectures.items.map(\.id) == [1, 2])

        viewModel.queryText = ""
        #expect(viewModel.resultState == .idle)
    }

    @Test func scrollingToTheEndAppendsTheNextPageOnce() async throws {
        let viewModel = makeViewModel(store: StubFilterStore())
        viewModel.queryText = "인공지능"
        try await viewModel.search()

        await viewModel.loadMoreIfNeeded(after: .stub(id: 2))
        await viewModel.loadMoreIfNeeded(after: .stub(id: 3))

        guard case .loaded(let results) = viewModel.resultState else {
            Issue.record("Expected loaded results")
            return
        }
        #expect(results.lectures.items.map(\.id) == [1, 2, 3])
        #expect(results.lectures.nextCursor == nil)
    }

    @Test func applyingFiltersPersistsAndSearches() async throws {
        let store = StubFilterStore()
        let viewModel = makeViewModel(store: store)
        let tag = SearchTag.credit(3)

        try await viewModel.applyFilterTags([tag])

        #expect(viewModel.isSearchActive)
        #expect(store.tags.value == [tag])
        guard case .loaded(let results) = viewModel.resultState else {
            Issue.record("Expected loaded results")
            return
        }
        #expect(results.query.tags == [tag])
    }

    @Test func restoresPersistedFilters() {
        let tag = SearchTag.academicYear("1학년")
        let viewModel = makeViewModel(store: StubFilterStore(tags: [tag]))
        #expect(viewModel.filterTags == [tag])
    }

    @Test func pickingAnotherSemesterReplacesTheFirst() {
        let first = SearchTag.semester(Quarter(year: 2025, semester: .first))
        let second = SearchTag.semester(Quarter(year: 2025, semester: .second))
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository()
        } operation: {
            EvaluationFilterViewModel(selectedTags: [.credit(3), first])
        }

        viewModel.toggle(second)
        viewModel.toggle(.credit(2))

        #expect(viewModel.selectedTags == [.credit(3), second, .credit(2)])
    }

    @Test func editingTheTextWhileSearchingStillShowsTheResults() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = makeViewModel(store: StubFilterStore(), repository: repository)
        viewModel.queryText = "인공"
        repository.duringNextFetch.setValue { await MainActor.run { viewModel.queryText = "인공지능" } }

        try await viewModel.search()

        guard case .loaded(let results) = viewModel.resultState else {
            Issue.record("Expected loaded results")
            return
        }
        #expect(results.query.text == "인공")
        #expect(viewModel.submittedQuery?.text == "인공")
    }

    @Test func cancellingWhileSearchingWithFiltersDropsTheResults() async throws {
        let repository = StubEvaluationRepository()
        let viewModel = makeViewModel(store: StubFilterStore(tags: [.credit(3)]), repository: repository)
        viewModel.queryText = "인공지능"
        repository.duringNextFetch.setValue { await MainActor.run { viewModel.queryText = "" } }

        try await viewModel.search()

        #expect(viewModel.resultState == .idle)
    }

    @Test func clearingTheTextDropsItsResultsButKeepsFilterOnlyResults() async throws {
        let viewModel = makeViewModel(store: StubFilterStore(tags: [.credit(3)]))
        viewModel.queryText = "인공지능"
        try await viewModel.search()
        viewModel.queryText = ""
        #expect(viewModel.resultState == .idle)

        try await viewModel.search()
        viewModel.queryText = "인"
        viewModel.queryText = ""
        guard case .loaded = viewModel.resultState else {
            Issue.record("Expected the filter-only results to stay")
            return
        }
    }

    private func makeViewModel(
        store: StubFilterStore,
        repository: StubEvaluationRepository = StubEvaluationRepository()
    ) -> EvaluationSearchViewModel {
        withTestDependencies {
            $0.evaluationRepository = repository
            $0.evaluationSearchFilterStore = store
        } operation: {
            EvaluationSearchViewModel()
        }
    }
}
