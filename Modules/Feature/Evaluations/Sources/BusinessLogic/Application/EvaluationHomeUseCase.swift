//
//  EvaluationHomeUseCase.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import TimetableInterface

struct EvaluationHomeUseCase: Sendable {
    private let repository: any EvaluationRepository

    init(repository: any EvaluationRepository) {
        self.repository = repository
    }

    func loadHome() async throws -> EvaluationHomeContent {
        let sorts = try await repository.fetchMainSorts()
        guard let recommendedSort = sorts.first(where: { $0.kind == .recommended }),
            let latestSort = sorts.first(where: { $0.kind == .latest })
        else {
            throw EvaluationError.missingRequiredSort
        }

        async let mainPage = repository.fetchEvaluations(sort: recommendedSort, cursor: nil)
        async let takenLectureGroups = loadTakenLectureGroups()

        return try await EvaluationHomeContent(
            selectedSort: recommendedSort,
            availableSorts: [recommendedSort, latestSort],
            mainFeed: mainPage.items,
            takenLectureGroups: takenLectureGroups
        )
    }

    /// Loads taken lectures grouped by semester, most recent first.
    func loadTakenLectureGroups() async throws -> [TakenLectureGroup] {
        let lectures = try await repository.fetchTakenLectures()
        return Dictionary(grouping: lectures, by: \.takenQuarter)
            .map { TakenLectureGroup(quarter: $0.key, lectures: $0.value) }
            .sorted { $0.quarter > $1.quarter }
    }
}
