//
//  LiveDependencies.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import Foundation

enum EvaluationRepositoryKey: DependencyKey {
    static let liveValue: any EvaluationRepository = EvaluationAPIRepository()
    static let previewValue: any EvaluationRepository = EvaluationPreviewRepository()
}

enum EvaluationSearchFilterStoreKey: DependencyKey {
    static let liveValue: any EvaluationSearchFilterStore = EvaluationSearchFilterUserDefaultsStore()
    static let previewValue: any EvaluationSearchFilterStore = EvaluationSearchFilterUserDefaultsStore()
}

enum EvaluationEmailVerificationStatusStoreKey: DependencyKey {
    static let liveValue = EvaluationEmailVerificationStatusStore()
    static var previewValue: EvaluationEmailVerificationStatusStore { EvaluationEmailVerificationStatusStore() }
}

extension DependencyValues {
    var evaluationRepository: any EvaluationRepository {
        get { self[EvaluationRepositoryKey.self] }
        set { self[EvaluationRepositoryKey.self] = newValue }
    }

    var evaluationEmailVerificationStatusStore: EvaluationEmailVerificationStatusStore {
        get { self[EvaluationEmailVerificationStatusStoreKey.self] }
        set { self[EvaluationEmailVerificationStatusStoreKey.self] = newValue }
    }

    var evaluationSearchFilterStore: any EvaluationSearchFilterStore {
        get { self[EvaluationSearchFilterStoreKey.self] }
        set { self[EvaluationSearchFilterStoreKey.self] = newValue }
    }
}

/// Serves ``EvaluationSampleContent`` with a short delay so previews show their loading states.
struct EvaluationPreviewRepository: EvaluationRepository {
    private typealias Sample = EvaluationSampleContent

    func fetchMainSorts() async throws -> [EvaluationSort] {
        try await simulateNetworkDelay()
        return Sample.sorts
    }

    func fetchEvaluations(sort: EvaluationSort, cursor: String?) async throws -> CursorPage<EvaluationWithLecture> {
        try await simulateNetworkDelay()
        let feed = sort.kind == .recommended ? Sample.feed : Sample.feed.reversed()
        return CursorPage(items: feed, nextCursor: nil)
    }

    func fetchTakenLectures() async throws -> [TakenLecture] {
        try await simulateNetworkDelay()
        return Sample.takenLectures
    }

    func fetchLectureSummary(lectureID: EvaluationLectureID) async throws -> LectureEvaluationSummary {
        try await simulateNetworkDelay()
        return Sample.summary
    }

    func fetchLectureEvaluations(
        lectureID: EvaluationLectureID,
        sort: EvaluationSort.Kind,
        cursor: String?
    ) async throws -> CursorPage<LectureEvaluation> {
        try await simulateNetworkDelay()
        let evaluations = Sample.feed.map(\.evaluation)
        return CursorPage(items: sort == .recommended ? evaluations : evaluations.reversed(), nextCursor: nil)
    }

    func fetchMyEvaluations(cursor: String?) async throws -> CursorPage<EvaluationWithLecture> {
        try await simulateNetworkDelay()
        return CursorPage(items: Sample.feed, nextCursor: nil)
    }

    func fetchSearchTagGroups() async throws -> [SearchTagGroup] {
        try await simulateNetworkDelay()
        return Sample.tagGroups
    }

    func searchLectures(query: LectureSearchQuery, page: Int) async throws -> LectureSearchPage {
        try await simulateNetworkDelay()
        return LectureSearchPage(results: Sample.searchResults, page: page, isLast: true)
    }

    func fetchWriteTarget(lectureID: EvaluationLectureID) async throws -> EvaluationWriteTarget {
        try await simulateNetworkDelay()
        return Sample.writeTarget
    }

    func createEvaluation(_ submission: EvaluationSubmission) async throws -> EvaluationID {
        try await simulateNetworkDelay()
        return EvaluationID(999)
    }

    func updateEvaluation(id: EvaluationID, _ submission: EvaluationSubmission) async throws -> LectureEvaluation {
        try await simulateNetworkDelay()
        let evaluations = Sample.feed.map(\.evaluation) + Sample.takenLectures.flatMap(\.recentEvaluations)
        let edited = evaluations.first { $0.id == id } ?? evaluations[0]
        return LectureEvaluation(
            id: id,
            lectureID: edited.lectureID,
            rating: submission.rating,
            scores: submission.scores,
            content: submission.content,
            quarter: edited.quarter,
            like: edited.like,
            permissions: edited.permissions
        )
    }

    func deleteEvaluation(id: EvaluationID) async throws {}
    /// Mirrors the server by toggling the fixture's like state, which is all previews need.
    func setLiked(_ isLiked: Bool, evaluationID: EvaluationID) async throws -> EvaluationLike {
        let evaluations = Sample.feed.map(\.evaluation) + Sample.takenLectures.flatMap(\.recentEvaluations)
        let like = evaluations.first { $0.id == evaluationID }?.like ?? EvaluationLike(count: 0, isLiked: false)
        return like.isLiked == isLiked ? like : like.toggled()
    }
    func reportEvaluation(id: EvaluationID, reason: String) async throws {}

    private func simulateNetworkDelay() async throws {
        try await Task.sleep(for: .milliseconds(600))
    }
}
