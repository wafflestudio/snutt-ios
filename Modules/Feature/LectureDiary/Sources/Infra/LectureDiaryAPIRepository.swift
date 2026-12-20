#if FEATURE_LECTURE_DIARY
//
//  LectureDiaryAPIRepository.swift
//  SNUTT
//
//  Copyright © 2025 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Dependencies
import Foundation
import TimetableInterface

struct LectureDiaryAPIRepository: LectureDiaryRepository {
    @Dependency(\.apiClient) private var apiClient

    init() {}

    func fetchTargetLecture() async throws -> DiaryTargetLecture {
        let semesterStatus = try await apiClient.getSemesterStatus().ok.body.json
        let yearAndSemester = semesterStatus.current ?? semesterStatus.next
        let responseDto = try await apiClient.getRandomTargetLecture(
            query: .init(
                year: yearAndSemester.year,
                semester: try require(.init(rawValue: yearAndSemester.semester.rawValue))
            )
        ).ok.body.json
        return .init(
            lectureID: LectureID(rawValue: responseDto.lectureId),
            lectureTitle: responseDto.courseTitle
        )
    }

    func fetchClassTypeList() async throws -> [AnswerOption] {
        let response = try await apiClient.getDailyClassTypes().ok.body.json
        return response.map { .init(id: $0.id, content: $0.name) }
    }

    public func fetchDiaryList() async throws -> [DiarySubmissionsOfYearSemester] {
        try await apiClient.getMySubmissions().ok.body.json.map { try $0.toDiaryList() }
    }

    func fetchQuestionnaire(for lectureID: LectureID, with classTypes: [String]) async throws -> QuestionnaireItem {
        let requestDto = Components.Schemas.DiaryQuestionnaireRequestDto(
            dailyClassTypes: classTypes,
            lectureId: lectureID.rawValue
        )
        let response = try await apiClient.getQuestionnaireFromDailyClassTypes(body: .json(requestDto)).ok.body.json
        return .init(dto: response)
    }

    public func submitDiary(_ submission: DiarySubmission) async throws {
        let requestDto = Components.Schemas.DiarySubmissionRequestDto(
            comment: submission.comment ?? "",
            dailyClassTypes: submission.dailyClassTypes,
            lectureId: submission.lectureID.rawValue,
            questionAnswers: submission.questionAnswers.map {
                .init(answerIndex: Int32($0.answerIndex), questionId: $0.questionID.rawValue)
            }
        )
        let _ = try await apiClient.submitDiary(body: .json(requestDto))
    }

    public func deleteDiary(diaryID: DiaryID) async throws {
        let _ = try await apiClient.removeDiarySubmission(path: .init(id: diaryID.rawValue))
    }
}

// MARK: - DTO Conversion (Infra layer only)

extension QuestionnaireItem {
    init(dto: Components.Schemas.DiaryQuestionnaireDto) {
        self.init(
            lectureTitle: dto.courseTitle,
            questions: dto.questions.map {
                .init(
                    id: DiaryQuestionID(rawValue: $0.id),
                    question: $0.question,
                    subQuestion: nil,
                    options: $0.answers.enumerated().map { (index, answer) in
                        .init(id: "\(index)", content: answer)
                    }
                )
            },
            nextLecture: dto.nextLecture.map { .init(id: LectureID(rawValue: $0.lectureId), title: $0.courseTitle) }
        )
    }
}

extension Components.Schemas.DiarySubmissionsOfYearSemesterDto {
    func toDiaryList() throws -> DiarySubmissionsOfYearSemester {
        .init(
            quarter: .init(year: Int(year), semester: try require(Semester(rawValue: Int(semester)))),
            diaryList: submissions.map { .init(dto: $0) }
        )
    }
}

extension DiarySummary {
    init(dto: Components.Schemas.DiarySubmissionSummaryDto) {
        self.init(
            id: DiaryID(rawValue: dto.id),
            lectureID: LectureID(rawValue: dto.lectureId),
            date: dto.date,
            lectureTitle: dto.courseTitle,
            shortQuestionReplies: dto.shortQuestionReplies.map {
                .init(question: $0.question, answer: $0.answer)
            },
            comment: dto.comment
        )
    }
}
#endif
