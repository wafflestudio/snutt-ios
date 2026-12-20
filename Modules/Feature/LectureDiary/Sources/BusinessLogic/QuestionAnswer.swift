#if FEATURE_LECTURE_DIARY
//
//  QuestionAnswer.swift
//  SNUTT
//
//  Copyright © 2025 wafflestudio.com. All rights reserved.
//

import Foundation

public struct QuestionAnswer: Sendable, Equatable {
    public let questionID: DiaryQuestionID
    public let answerIndex: Int

    public init(questionID: DiaryQuestionID, answerIndex: Int) {
        self.questionID = questionID
        self.answerIndex = answerIndex
    }
}
#endif
