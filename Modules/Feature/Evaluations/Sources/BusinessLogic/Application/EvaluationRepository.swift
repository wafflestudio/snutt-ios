//
//  EvaluationRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// A data access contract for the native evaluation flow.
protocol EvaluationRepository: Sendable {
    func fetchMainSorts() async throws -> [EvaluationSort]
    func fetchEvaluations(sort: EvaluationSort, cursor: String?) async throws -> CursorPage<EvaluationWithLecture>
    func fetchTakenLectures() async throws -> [TakenLecture]

    func fetchLectureSummary(lectureID: EvaluationLectureID) async throws -> LectureEvaluationSummary
    /// Fetches a lecture's evaluations, with the current user's own on top of the first page.
    func fetchLectureEvaluations(
        lectureID: EvaluationLectureID,
        sort: EvaluationSort.Kind,
        cursor: String?
    ) async throws -> CursorPage<LectureEvaluation>
    func fetchMyEvaluations(cursor: String?) async throws -> CursorPage<EvaluationWithLecture>

    func fetchSearchTagGroups() async throws -> [SearchTagGroup]
    func searchLectures(query: LectureSearchQuery, page: Int) async throws -> LectureSearchPage

    func fetchWriteTarget(lectureID: EvaluationLectureID) async throws -> EvaluationWriteTarget
    func createEvaluation(_ submission: EvaluationSubmission) async throws -> EvaluationID
    /// Returns the evaluation as the server holds it after the edit.
    func updateEvaluation(id: EvaluationID, _ submission: EvaluationSubmission) async throws -> LectureEvaluation
    func deleteEvaluation(id: EvaluationID) async throws
    /// Returns the like state the server holds after the change.
    func setLiked(_ isLiked: Bool, evaluationID: EvaluationID) async throws -> EvaluationLike
    func reportEvaluation(id: EvaluationID, reason: String) async throws
}

/// Persists the lecture search filters so they survive app launches.
protocol EvaluationSearchFilterStore: Sendable {
    func loadTags() -> [SearchTag]
    func saveTags(_ tags: [SearchTag])
}
