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
import FoundationUtility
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
        return response.map { .init(id: String($0.id), content: $0.name) }
    }

    public func fetchDiaryList() async throws -> [DiarySubmissionsOfYearSemester] {
        try await apiClient.getMySubmissions().ok.body.json.map { try $0.toDiaryList() }
    }

    func fetchQuestionnaire(for lectureID: LectureID, with classTypes: [String]) async throws -> QuestionnaireItem {
        let requestDto = Components.Schemas.DiaryQuestionnaireRequestDto(
            dailyClassTypes: classTypes,
            lectureId: lectureID.rawValue
        )
        let response = try await apiClient.getQuestionnaire(body: .json(requestDto)).ok.body.json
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
        _ = try await apiClient.submitDiary(body: .json(requestDto)).ok
    }

    public func deleteDiary(diaryID: DiaryID) async throws {
        _ = try await apiClient.removeDiarySubmission(path: .init(submissionId: diaryID.rawValue)).ok
    }
}

extension QuestionnaireItem {
    init(dto: Components.Schemas.DiaryQuestionnaireResponse) {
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

extension Components.Schemas.DiarySubmissionsOfYearSemesterResponse {
    func toDiaryList() throws -> DiarySubmissionsOfYearSemester {
        .init(
            quarter: .init(year: Int(year), semester: try require(Semester(rawValue: semester.rawValue))),
            diaryList: submissions.map { .init(dto: $0) }
        )
    }
}

extension DiarySummary {
    init(dto: Components.Schemas.DiarySubmissionSummaryResponse) {
        self.init(
            id: DiaryID(rawValue: dto.id),
            lectureID: dto.lectureId.map(LectureID.init(rawValue:)),
            date: Date(epochMilliseconds: dto.createdAt),
            lectureTitle: dto.courseTitle,
            shortQuestionReplies: dto.shortQuestionReplies.map {
                .init(question: $0.shortQuestion, answer: $0.shortAnswer)
            },
            comment: dto.comment
        )
    }
}
#endif
