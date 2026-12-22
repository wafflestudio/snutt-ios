import Dependencies
import Testing

@testable import Evaluations

@MainActor
struct EvaluationPageLoaderTests {
    private var content: PagedContent<LectureEvaluation> {
        PagedContent(items: (1...8).map { .stub(id: $0) }, nextCursor: "next")
    }

    @Test func loadsTheNextPageOnceARowNearTheEndAppears() async {
        let loader = EvaluationPageLoader()
        let requestedCursors = LockIsolated<[EvaluationCursor]>([])
        let fetch: (EvaluationCursor) async throws -> CursorPage<LectureEvaluation> = { cursor in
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
