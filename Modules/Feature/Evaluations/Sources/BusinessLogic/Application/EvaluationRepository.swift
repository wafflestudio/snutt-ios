//
//  EvaluationRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// A data access contract for the native evaluation flow.
protocol EvaluationRepository: Sendable {
    func fetchEvaluations(
        sort: EvaluationSort,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<EvaluationWithLecture>
    func fetchTakenLectures() async throws -> [TakenLecture]

    func fetchLectureSummary(lectureID: EvaluationLectureID) async throws -> LectureEvaluationSummary
    /// Fetches a lecture's evaluations, with the current user's own on top of the first page.
    func fetchLectureEvaluations(
        lectureID: EvaluationLectureID,
        sort: EvaluationSort,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<LectureEvaluation>
    func fetchEvaluation(id: EvaluationID) async throws -> LectureEvaluation
    func fetchMyEvaluations(cursor: EvaluationCursor?) async throws -> CursorPage<EvaluationWithLecture>

    func fetchSearchTagGroups() async throws -> [SearchTagGroup]
    func searchLectures(
        query: LectureSearchQuery,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<LectureSearchResult>

    func fetchWriteTarget(lectureID: EvaluationLectureID) async throws -> EvaluationWriteTarget
    func createEvaluation(
        _ submission: EvaluationSubmission,
        for semesterLectureID: SemesterLectureID
    ) async throws -> EvaluationID
    /// Returns the evaluation as the server holds it after the edit.
    /// - Parameter semesterLectureID: The semester to move the evaluation to, or `nil` to leave it where it is.
    func updateEvaluation(
        id: EvaluationID,
        _ submission: EvaluationSubmission,
        movingTo semesterLectureID: SemesterLectureID?
    ) async throws -> LectureEvaluation
    func deleteEvaluation(id: EvaluationID) async throws
    /// Returns the like state the server holds after the change.
    func setLiked(_ isLiked: Bool, evaluationID: EvaluationID) async throws -> EvaluationLike
    func reportEvaluation(id: EvaluationID, reason: String) async throws
}
