#if FEATURE_LECTURE_DIARY
//
//  QuestionItem.swift
//  SNUTT
//
//  Copyright © 2025 wafflestudio.com. All rights reserved.
//

import Foundation
import Tagged
import TimetableInterface

public struct QuestionnaireItem: Sendable {
    public let lectureTitle: String
    public let questions: [QuestionItem]
    public let nextLecture: NextLecture?
}

public struct QuestionItem: Sendable, Identifiable, Equatable {
    public let id: DiaryQuestionID
    public let question: String
    public let subQuestion: String?
    public let options: [AnswerOption]

    public init(
        id: DiaryQuestionID,
        question: String,
        subQuestion: String?,
        options: [AnswerOption]
    ) {
        self.id = id
        self.question = question
        self.subQuestion = subQuestion
        self.options = options
    }
}

public struct NextLecture: Sendable {
    public let id: LectureID
    public let title: String
}
#endif
