//
//  EvaluationAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Dependencies
import Foundation
import TimetableInterface

/// Reads and writes evaluations through the `v2` API.
///
/// What the app calls a lecture here is a *course* on the server: a course number paired with an instructor.
/// The server's *lecture* is one class of a course in one semester.
struct EvaluationAPIRepository: EvaluationRepository {
    @Dependency(\.apiClient) private var apiClient

    func fetchEvaluations(
        sort: EvaluationSort,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<EvaluationWithLecture> {
        try await apiClient.getEvaluationsByTag(
            path: .init(tag: sort.tag),
            query: .init(cursor: cursor?.rawValue)
        ).ok.body.json.page { try $0.evaluationWithLecture() }
    }

    func fetchTakenLectures() async throws -> [TakenLecture] {
        try await apiClient.getMyLatestLectures().ok.body.json.map { try $0.takenLecture() }
    }

    func fetchLectureSummary(lectureID: EvaluationLectureID) async throws -> LectureEvaluationSummary {
        async let course = apiClient.getCourse(path: .init(courseId: lectureID.rawValue)).ok.body.json
        async let summary = apiClient.getEvaluationSummaryOfCourse(path: .init(courseId: lectureID.rawValue)).ok.body
            .json
        return try await summary.lectureEvaluationSummary(of: course)
    }

    func fetchLectureEvaluations(
        lectureID: EvaluationLectureID,
        sort: EvaluationSort,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<LectureEvaluation> {
        try await apiClient.getEvaluationsOfCourse(
            path: .init(courseId: lectureID.rawValue),
            query: .init(cursor: cursor?.rawValue, sort: sort.queryValue)
        ).ok.body.json.page { try $0.lectureEvaluation() }
    }

    func fetchEvaluation(id: EvaluationID) async throws -> LectureEvaluation {
        try await apiClient.getEvaluation(path: .init(evaluationId: id.rawValue)).ok.body.json.lectureEvaluation()
    }

    func fetchMyEvaluations(cursor: EvaluationCursor?) async throws -> CursorPage<EvaluationWithLecture> {
        try await apiClient.getMyEvaluations(query: .init(cursor: cursor?.rawValue)).ok.body.json
            .page { try $0.evaluationWithLecture() }
    }

    func fetchSearchTagGroups() async throws -> [SearchTagGroup] {
        try await apiClient.getCourseTagList().ok.body.json.searchTagGroups()
    }

    func searchLectures(
        query: LectureSearchQuery,
        cursor: EvaluationCursor?
    ) async throws -> CursorPage<LectureSearchResult> {
        let response = try await apiClient.searchCourses(query: .init(query, cursor: cursor)).ok.body.json
        return CursorPage(
            items: response.content.map(\.lectureSearchResult),
            nextCursor: response.last ? nil : response.cursor.map(EvaluationCursor.init(rawValue:))
        )
    }

    func fetchWriteTarget(lectureID: EvaluationLectureID) async throws -> EvaluationWriteTarget {
        try await apiClient.getCourse(path: .init(courseId: lectureID.rawValue)).ok.body.json.writeTarget()
    }

    func createEvaluation(
        _ submission: EvaluationSubmission,
        for semesterLectureID: SemesterLectureID
    ) async throws -> EvaluationID {
        let response = try await apiClient.createEvaluation(
            path: .init(lectureId: semesterLectureID.rawValue),
            body: .json(
                .init(
                    content: submission.content,
                    gains: submission.scores.gains,
                    gradeSatisfaction: submission.scores.gradeSatisfaction,
                    lifeBalance: submission.scores.lifeBalance,
                    rating: submission.rating,
                    teachingSkill: submission.scores.teachingSkill
                )
            )
        ).ok.body.json
        return EvaluationID(response.id)
    }

    func updateEvaluation(
        id: EvaluationID,
        _ submission: EvaluationSubmission,
        movingTo semesterLectureID: SemesterLectureID?
    ) async throws -> LectureEvaluation {
        try await apiClient.updateEvaluation(
            path: .init(evaluationId: id.rawValue),
            body: .json(
                .init(
                    content: submission.content,
                    gains: submission.scores.gains,
                    gradeSatisfaction: submission.scores.gradeSatisfaction,
                    lectureId: semesterLectureID?.rawValue,
                    lifeBalance: submission.scores.lifeBalance,
                    rating: submission.rating,
                    teachingSkill: submission.scores.teachingSkill
                )
            )
        ).ok.body.json.lectureEvaluation()
    }

    func deleteEvaluation(id: EvaluationID) async throws {
        _ = try await apiClient.deleteEvaluation(path: .init(evaluationId: id.rawValue)).ok
    }

    func setLiked(_ isLiked: Bool, evaluationID: EvaluationID) async throws -> EvaluationLike {
        let response =
            if isLiked {
                try await apiClient.likeEvaluation(path: .init(evaluationId: evaluationID.rawValue)).ok.body.json
            } else {
                try await apiClient.cancelLikeEvaluation(path: .init(evaluationId: evaluationID.rawValue)).ok.body.json
            }
        return EvaluationLike(count: Int(response.likeCount), isLiked: response.isLiked)
    }

    func reportEvaluation(id: EvaluationID, reason: String) async throws {
        _ = try await apiClient.reportEvaluation(
            path: .init(evaluationId: id.rawValue),
            body: .json(.init(content: reason))
        ).ok
    }
}

// MARK: - Requests

extension EvaluationSort {
    fileprivate var tag: Operations.getEvaluationsByTag.Input.Path.tagPayload {
        switch self {
        case .recommended: .RECOMMENDED
        case .latest: .RECENT
        }
    }

    fileprivate var queryValue: Operations.getEvaluationsOfCourse.Input.Query.sortPayload {
        switch self {
        case .recommended: .RECOMMENDED
        case .latest: .LATEST
        }
    }
}

extension Operations.searchCourses.Input.Query {
    init(_ query: LectureSearchQuery, cursor: EvaluationCursor?) throws {
        self.init(query: query.trimmedText, cursor: cursor?.rawValue)
        for tag in query.tags {
            switch tag {
            case .academicYear(let name): academicYear = (academicYear ?? []) + [name]
            case .classification(let name): classification = (classification ?? []) + [name]
            case .credit(let value): credit = (credit ?? []) + [Int32(value)]
            case .department(let name): department = (department ?? []) + [name]
            case .category(let name): category = (category ?? []) + [name]
            case .semester(let quarter):
                year = Int32(quarter.year)
                semester = try require(.init(rawValue: quarter.semester.rawValue))
            }
        }
    }
}

// MARK: - DTO Mapping

extension Components.Schemas.CursorPageEvaluationResponse {
    func page<Item>(
        _ transform: (Components.Schemas.EvaluationResponse) throws -> Item
    ) rethrows -> CursorPage<Item> {
        CursorPage(
            items: try content.map(transform),
            nextCursor: last ? nil : cursor.map(EvaluationCursor.init(rawValue:))
        )
    }
}

extension Components.Schemas.EvaluationResponse {
    func lectureEvaluation() throws -> LectureEvaluation {
        LectureEvaluation(
            id: EvaluationID(id),
            lectureID: EvaluationLectureID(courseId),
            rating: rating,
            scores: EvaluationScores(
                gradeSatisfaction: gradeSatisfaction,
                teachingSkill: teachingSkill,
                gains: gains,
                lifeBalance: lifeBalance
            ),
            content: content.trimmingCharacters(in: .whitespacesAndNewlines),
            quarter: try Quarter(year: year, semester: semester.rawValue),
            like: EvaluationLike(count: Int(likeCount), isLiked: isLiked),
            permissions: isMine ? .modify : .report
        )
    }

    func evaluationWithLecture() throws -> EvaluationWithLecture {
        EvaluationWithLecture(
            evaluation: try lectureEvaluation(),
            lecture: EvaluationLectureBrief(courseID: courseId, title: courseTitle, instructor: instructor)
        )
    }
}

extension Components.Schemas.TakenLectureResponse {
    func takenLecture() throws -> TakenLecture {
        TakenLecture(
            info: EvaluationLectureInfo(
                brief: EvaluationLectureBrief(courseID: id, title: title, instructor: instructor),
                department: department?.nilIfBlank,
                classification: classification?.nilIfBlank,
                credit: credit.map(Int.init)
            ),
            takenQuarter: try Quarter(year: takenYear, semester: takenSemester.rawValue),
            averageRating: evalCount > 0 ? avgRating : nil,
            recentEvaluations: try recentEvaluations.map { try $0.lectureEvaluation() },
            hasMyEvaluation: myEvaluationExists
        )
    }
}

extension Components.Schemas.CourseEvaluationDetailsResponse {
    func lectureEvaluationSummary(of detail: Components.Schemas.CourseDetailResponse) -> LectureEvaluationSummary {
        // The course itself has no department or credit. The server lists its lectures most recent first.
        let latestLecture = detail.lectures.first
        return LectureEvaluationSummary(
            info: EvaluationLectureInfo(
                brief: detail.course.lectureBrief,
                department: latestLecture?.department?.nilIfBlank,
                classification: latestLecture?.classification?.nilIfBlank,
                credit: latestLecture.map { Int($0.credit) }
            ),
            averageRating: avgRating,
            averageScores: EvaluationScores(
                gradeSatisfaction: avgGradeSatisfaction,
                teachingSkill: avgTeachingSkill,
                gains: avgGains,
                lifeBalance: avgLifeBalance
            ),
            evaluationCount: Int(evalCount)
        )
    }
}

extension Components.Schemas.CourseResponse {
    var lectureBrief: EvaluationLectureBrief {
        EvaluationLectureBrief(courseID: id, title: title, instructor: instructor)
    }

    /// The server's search results leave out the department, classification and credit.
    var lectureSearchResult: LectureSearchResult {
        LectureSearchResult(
            info: EvaluationLectureInfo(
                brief: lectureBrief,
                department: nil,
                classification: nil,
                credit: nil
            ),
            averageRating: evaluation.avgRating,
            evaluationCount: Int(evaluation.evalCount)
        )
    }
}

extension Components.Schemas.CourseDetailResponse {
    /// An evaluation belongs to a semester rather than a class, so classes in the same semester make one choice.
    func writeTarget() throws -> EvaluationWriteTarget {
        let semesterLectures = try lectures.map {
            SemesterLecture(
                id: SemesterLectureID($0.id),
                quarter: try Quarter(year: $0.year, semester: $0.semester.rawValue),
                hasMyEvaluation: $0.myEvaluationExists
            )
        }
        return EvaluationWriteTarget(
            lecture: course.lectureBrief,
            semesterLectures: Dictionary(
                semesterLectures.map { ($0.quarter, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            .values
            .sorted { $0.quarter > $1.quarter }
        )
    }
}

extension Components.Schemas.CourseTagListResponse {
    func searchTagGroups() throws -> [SearchTagGroup] {
        let groups = [
            SearchTagGroup(kind: .academicYear, tags: academicYear.map(SearchTag.academicYear)),
            SearchTagGroup(kind: .classification, tags: classification.map(SearchTag.classification)),
            SearchTagGroup(kind: .credit, tags: credit.map { .credit(Int($0)) }),
            SearchTagGroup(kind: .department, tags: department.map(SearchTag.department)),
            SearchTagGroup(kind: .category, tags: category.map(SearchTag.category)),
            SearchTagGroup(
                kind: .semester,
                tags: try semesters.map { .semester(try Quarter(year: $0.year, semester: $0.semester.rawValue)) }
            ),
        ]
        return groups.filter { !$0.tags.isEmpty }
    }
}

extension EvaluationLectureBrief {
    fileprivate init(courseID: Int64, title: String, instructor: String) {
        self.init(
            id: EvaluationLectureID(courseID),
            title: title.trimmingCharacters(in: .whitespaces),
            instructor: instructor.nilIfBlank
        )
    }
}

extension EvaluationScores {
    /// Returns `nil` unless all four criteria are present, as with evaluations migrated from the legacy service.
    fileprivate init?(gradeSatisfaction: Double?, teachingSkill: Double?, gains: Double?, lifeBalance: Double?) {
        guard let gradeSatisfaction, let teachingSkill, let gains, let lifeBalance else { return nil }
        self.init(
            gradeSatisfaction: gradeSatisfaction,
            teachingSkill: teachingSkill,
            gains: gains,
            lifeBalance: lifeBalance
        )
    }
}

extension Quarter {
    fileprivate init(year: Int32, semester: Int) throws {
        self.init(year: Int(year), semester: try require(Semester(rawValue: semester)))
    }
}

extension String {
    fileprivate var nilIfBlank: String? {
        trimmingCharacters(in: .whitespaces).isEmpty ? nil : self
    }
}
