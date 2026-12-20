#if FEATURE_LECTURE_DIARY
//
//  LectureDiaryRepository.swift
//  SNUTT
//
//  Copyright © 2025 wafflestudio.com. All rights reserved.
//

import Foundation
import Spyable
import TimetableInterface

@Spyable
public protocol LectureDiaryRepository: Sendable {
    func fetchClassTypeList() async throws -> [AnswerOption]
    func fetchTargetLecture() async throws -> DiaryTargetLecture
    func fetchDiaryList() async throws -> [DiarySubmissionsOfYearSemester]
    func fetchQuestionnaire(for lectureID: LectureID, with classTypes: [String]) async throws -> QuestionnaireItem
    func submitDiary(_ submission: DiarySubmission) async throws
    func deleteDiary(diaryID: DiaryID) async throws
}
#endif
