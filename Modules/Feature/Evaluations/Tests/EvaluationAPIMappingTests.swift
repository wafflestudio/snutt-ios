import APIClientInterface
import Foundation
import Testing
import TimetableInterface

@testable import Evaluations

struct EvaluationAPIMappingTests {
    private typealias Schemas = Components.Schemas

    private func evaluationJSON(id: Int = 1, isMine: Bool = false, scores: String = "") -> String {
        """
        {
          "id": \(id), "courseId": 49268, "courseTitle": "창의적통합설계2 ", "instructor": "Chenglin Fan",
          "content": "  좋은 수업\\n", \(scores) "rating": 4.0, "likeCount": 2, "isLiked": true,
          "fromSnuev": false, "year": 2026, "semester": 1, "isMine": \(isMine)
        }
        """
    }

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    @Test func mapsAnEvaluationWithItsLecture() throws {
        let scores = #""gradeSatisfaction": 3.0, "teachingSkill": 4.0, "gains": 5.0, "lifeBalance": 2.5,"#
        let item = try decode(Schemas.EvaluationResponse.self, evaluationJSON(scores: scores)).evaluationWithLecture()

        #expect(item.lecture == EvaluationLectureBrief(id: 49268, title: "창의적통합설계2", instructor: "Chenglin Fan"))
        #expect(item.evaluation.lectureID == 49268)
        #expect(item.evaluation.content == "좋은 수업")
        #expect(item.evaluation.quarter == Quarter(year: 2026, semester: .first))
        #expect(item.evaluation.scores?.lifeBalance == 2.5)
        #expect(item.evaluation.like == EvaluationLike(count: 2, isLiked: true))
    }

    @Test func onlyTheAuthorEditsAndOnlyOthersReport() throws {
        let mine = try decode(Schemas.EvaluationResponse.self, evaluationJSON(isMine: true)).lectureEvaluation()
        let others = try decode(Schemas.EvaluationResponse.self, evaluationJSON(isMine: false)).lectureEvaluation()

        #expect(mine.permissions == .modify)
        #expect(others.permissions == .report)
    }

    @Test func legacyEvaluationsWithoutScoresMapToNilScores() throws {
        let evaluation = try decode(Schemas.EvaluationResponse.self, evaluationJSON()).lectureEvaluation()
        #expect(evaluation.scores == nil)
    }

    @Test(arguments: [(isLast: false, expected: EvaluationCursor?("next")), (isLast: true, expected: nil)])
    func pageKeepsTheCursorUnlessItIsTheLast(isLast: Bool, expected: EvaluationCursor?) throws {
        let json = #"{"content": [\#(evaluationJSON())], "cursor": "next", "last": \#(isLast), "size": 20}"#
        let page = try decode(Schemas.CursorPageEvaluationResponse.self, json).page { try $0.lectureEvaluation() }

        #expect(page.items.map(\.id) == [1])
        #expect(page.nextCursor == expected)
    }

    private func lecture(
        id: Int64,
        semester: Int,
        credit: Int32 = 3,
        isEvaluated: Bool = false
    ) throws
        -> Schemas.CourseLectureResponse
    {
        .init(
            classification: "전선",
            courseTitle: "창의적통합설계2",
            credit: credit,
            department: "컴퓨터공학부",
            id: id,
            lectureNumber: "00\(id)",
            myEvaluationExists: isEvaluated,
            semester: try #require(.init(rawValue: semester)),
            year: 2025
        )
    }

    private func detail(lectures: [Schemas.CourseLectureResponse]) -> Schemas.CourseDetailResponse {
        .init(
            course: .init(
                courseNumber: "M1522.000300",
                evaluation: .init(avgRating: 4, evalCount: 12),
                id: 49268,
                instructor: " ",
                title: "창의적통합설계2"
            ),
            lectures: lectures
        )
    }

    @Test func summaryTakesTheCourseInformationFromItsLatestLecture() throws {
        let response = Schemas.CourseEvaluationDetailsResponse(
            avgGains: 4,
            avgGradeSatisfaction: 3,
            avgLifeBalance: 2,
            avgRating: 4,
            avgTeachingSkill: 3.5,
            courseId: 49268,
            evalCount: 12
        )

        let summary = response.lectureEvaluationSummary(
            of: detail(lectures: [try lecture(id: 2, semester: 3), try lecture(id: 1, semester: 1, credit: 1)])
        )

        #expect(summary.evaluationCount == 12)
        #expect(summary.averageRating == 4)
        #expect(summary.averageScores?.teachingSkill == 3.5)
        #expect(summary.info.brief.instructor == nil)
        #expect(summary.info.metadataText == "컴퓨터공학부 · 전선 · \(EvaluationsStrings.lectureCredit(3))")
    }

    @Test func classesInOneSemesterMakeOneChoiceToWriteFor() throws {
        let target = try detail(lectures: [
            lecture(id: 1, semester: 1, isEvaluated: true),
            lecture(id: 2, semester: 1, isEvaluated: true),
            lecture(id: 3, semester: 3),
            lecture(id: 4, semester: 3),
        ]).writeTarget()

        #expect(
            target.semesterLectures == [
                SemesterLecture(id: 3, quarter: Quarter(year: 2025, semester: .second), hasMyEvaluation: false),
                SemesterLecture(id: 1, quarter: Quarter(year: 2025, semester: .first), hasMyEvaluation: true),
            ]
        )
    }

    @Test func takenLectureCarriesRatingRecentEvaluationsAndMyEvaluationState() throws {
        let json = """
            {
              "id": 49268, "lectureId": 7, "title": "편집디자인", "instructor": "김민지", "department": "디자인과",
              "courseNumber": "M1", "credit": 3, "academicYear": "3학년", "classification": "전선",
              "takenYear": 2025, "takenSemester": 3, "avgRating": 4.6, "evalCount": 12, "myEvaluationExists": true,
              "recentEvaluations": [\(evaluationJSON(isMine: true))]
            }
            """
        let lecture = try decode(Schemas.TakenLectureResponse.self, json).takenLecture()

        #expect(lecture.id == 49268)
        #expect(lecture.takenQuarter == Quarter(year: 2025, semester: .second))
        #expect(lecture.averageRating == 4.6)
        #expect(lecture.hasMyEvaluation)
        #expect(lecture.recentEvaluations.map(\.id) == [1])
    }

    @Test func tagListMapsToGroupsAndLeavesOutEmptyOnes() throws {
        let groups = try Schemas.CourseTagListResponse(
            academicYear: ["1학년"],
            category: [],
            categoryPre2025: ["사고와 표현"],
            classification: ["교양"],
            credit: [3],
            department: ["디자인과"],
            semesters: [.init(semester: ._3, year: 2025)]
        ).searchTagGroups()

        #expect(
            groups == [
                SearchTagGroup(kind: .academicYear, tags: [.academicYear("1학년")]),
                SearchTagGroup(kind: .classification, tags: [.classification("교양")]),
                SearchTagGroup(kind: .credit, tags: [.credit(3)]),
                SearchTagGroup(kind: .department, tags: [.department("디자인과")]),
                SearchTagGroup(kind: .semester, tags: [.semester(Quarter(year: 2025, semester: .second))]),
            ]
        )
    }

    @Test func searchSendsEveryFilter() throws {
        let query = LectureSearchQuery(
            text: " 인공지능 ",
            tags: [.credit(2), .credit(3), .department("디자인과"), .semester(Quarter(year: 2025, semester: .winter))]
        )

        let parameters = try Operations.searchCourses.Input.Query(query, cursor: "next")

        #expect(parameters.query == "인공지능")
        #expect(parameters.credit == [2, 3])
        #expect(parameters.department == ["디자인과"])
        #expect(parameters.classification == nil)
        #expect(parameters.year == 2025)
        #expect(parameters.semester?.rawValue == 4)
        #expect(parameters.cursor == "next")
    }
}
