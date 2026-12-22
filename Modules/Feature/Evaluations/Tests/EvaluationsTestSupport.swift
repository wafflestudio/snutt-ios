import APIClientInterface
import Dependencies
import Foundation
import TimetableInterface

@testable import Evaluations

/// `withDependencies` with a notification center of the test's own. Every list view model subscribes to one
/// as it is created, and the default test value fails any test that touches it.
func withTestDependencies<Result>(
    _ updateValues: (inout DependencyValues) throws -> Void,
    operation: () throws -> Result
) rethrows -> Result {
    try withDependencies {
        $0.notificationCenter = NotificationCenter()
        try updateValues(&$0)
    } operation: {
        try operation()
    }
}

struct StubError: Error {}

/// An error such as the API client throws when the server answers with a problem of this type.
func serverProblem(_ type: ProblemType) throws -> ServerProblem {
    try JSONDecoder().decode(ServerProblem.self, from: Data(#"{"type": "\#(type.rawValue)"}"#.utf8))
}

struct UpdateRequest: Equatable {
    let id: EvaluationID
    let semesterLectureID: SemesterLectureID?
}

struct LikeRequest: Equatable {
    let id: EvaluationID
    let isLiked: Bool
}

final class StubEvaluationRepository: EvaluationRepository {
    let feeds: LockIsolated<[EvaluationSort: [EvaluationWithLecture]]>
    let takenLectures: LockIsolated<[TakenLecture]>
    let averageRatings: [EvaluationLectureID: Double]
    let lectureEvaluations: [EvaluationSort: [LectureEvaluation]]
    let myEvaluationFeed: [EvaluationWithLecture]

    let failingSortKinds = LockIsolated<Set<EvaluationSort>>([])
    let likeError = LockIsolated<(any Error)?>(nil)
    let likeRequests = LockIsolated<[LikeRequest]>([])
    let updateRequests = LockIsolated<[UpdateRequest]>([])
    /// Runs once, after the next list request reads its response and before the caller receives it.
    let duringNextFetch = LockIsolated<(@Sendable () async throws -> Void)?>(nil)

    init(
        takenLectures: [TakenLecture] = [],
        averageRatings: [EvaluationLectureID: Double] = [:],
        myEvaluationFeed: [EvaluationWithLecture] = []
    ) {
        self.feeds = LockIsolated([
            .recommended: [.stub(id: 1), .stub(id: 2)],
            .latest: [.stub(id: 3)],
        ])
        self.takenLectures = LockIsolated(takenLectures)
        self.averageRatings = averageRatings
        self.lectureEvaluations = [
            .recommended: [.stub(id: 10), .stub(id: 11)],
            .latest: [.stub(id: 11), .stub(id: 10)],
        ]
        self.myEvaluationFeed = myEvaluationFeed
    }

    func fetchEvaluations(
        sort: EvaluationSort,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<EvaluationWithLecture> {
        let page = CursorPage(items: feeds.value[sort] ?? [], nextCursor: nil)
        let fails = failingSortKinds.value.contains(sort)
        try await runDuringNextFetch()
        if fails { throw StubError() }
        return page
    }

    private func runDuringNextFetch() async throws {
        let action = duringNextFetch.withValue { action in
            defer { action = nil }
            return action
        }
        try await action?()
    }

    func fetchTakenLectures() async throws -> [TakenLecture] { takenLectures.value }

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
        sort: EvaluationSort,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<LectureEvaluation> {
        try await runDuringNextFetch()
        if failingSortKinds.value.contains(sort) { throw StubError() }
        return CursorPage(items: lectureEvaluations[sort] ?? [], nextCursor: nil)
    }

    /// Someone else's like, so the count differs from what a client-side toggle gives.
    static let refetchedLike = EvaluationLike(count: 12, isLiked: true)

    func fetchEvaluation(id: EvaluationID) async throws -> LectureEvaluation {
        var evaluation = LectureEvaluation.stub(id: id)
        evaluation.like = Self.refetchedLike
        return evaluation
    }

    func fetchMyEvaluations(cursor: EvaluationCursor?) async throws -> CursorPage<EvaluationWithLecture> {
        CursorPage(items: myEvaluationFeed, nextCursor: nil)
    }

    func fetchSearchTagGroups() async throws -> [SearchTagGroup] { [] }

    func searchLectures(
        query: LectureSearchQuery,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<LectureSearchResult> {
        try await runDuringNextFetch()
        return cursor == nil
            ? CursorPage(items: [.stub(id: 1), .stub(id: 2)], nextCursor: "second")
            : CursorPage(items: [.stub(id: 2), .stub(id: 3)], nextCursor: nil)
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

    func createEvaluation(
        _ submission: EvaluationSubmission,
        for semesterLectureID: SemesterLectureID
    ) async throws -> EvaluationID { 1 }

    /// The like count an edit leaves, which no evaluation in the stub's lists starts with.
    static let likeCountAfterEdit = 7

    func updateEvaluation(
        id: EvaluationID,
        _ submission: EvaluationSubmission,
        movingTo semesterLectureID: SemesterLectureID?
    ) async throws -> LectureEvaluation {
        updateRequests.withValue { $0.append(UpdateRequest(id: id, semesterLectureID: semesterLectureID)) }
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
        if let error = likeError.value { throw error }
        likeRequests.withValue { $0.append(LikeRequest(id: evaluationID, isLiked: isLiked)) }
        return serverLike(isLiked: isLiked)
    }

    func reportEvaluation(id: EvaluationID, reason: String) async throws {}
}

struct StubFilterStore: EvaluationSearchFilterStore {
    let tags: LockIsolated<[SearchTag]>

    init(tags: [SearchTag] = []) {
        self.tags = LockIsolated(tags)
    }

    func loadTags() -> [SearchTag] { tags.value }
    func saveTags(_ tags: [SearchTag]) { self.tags.setValue(tags) }
}

extension LectureEvaluation {
    static func stub(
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
    static func stub(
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
    static func stub(id: EvaluationLectureID) -> EvaluationLectureInfo {
        EvaluationLectureInfo(
            brief: EvaluationLectureBrief(id: id, title: "강의 \(id)", instructor: nil),
            department: nil,
            classification: nil,
            credit: nil
        )
    }
}

extension LectureSearchResult {
    static func stub(id: EvaluationLectureID) -> LectureSearchResult {
        LectureSearchResult(info: .stub(id: id), averageRating: nil, evaluationCount: 0)
    }
}

extension TakenLecture {
    static func stub(
        id: EvaluationLectureID,
        quarter: Quarter,
        averageRating: Double? = nil,
        recentEvaluations: [LectureEvaluation] = [],
        hasMyEvaluation: Bool = false
    ) -> TakenLecture {
        TakenLecture(
            info: .stub(id: id),
            takenQuarter: quarter,
            averageRating: averageRating,
            recentEvaluations: recentEvaluations,
            hasMyEvaluation: hasMyEvaluation
        )
    }
}
